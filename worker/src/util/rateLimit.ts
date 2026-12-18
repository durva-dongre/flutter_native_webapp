/**
 * util/rateLimit.ts — Cache API burst limiting (eventually consistent, per-location —
 * the right trade for abuse control at this scale, not exact accounting) plus, where a
 * route has a configured per-turn budget, the turn-budget check.
 *
 * enforceRateLimit optionally takes a RequestAnalyticsContext so the burst-remaining
 * count and the turn-budget-used count are actually recorded into Analytics Engine
 * instead of always reading back as null — both fields exist on
 * RequestAnalyticsContext specifically to carry this.
 *
 * FIX (this revision) — enforceRateLimit now also optionally takes `ctx:
 * ExecutionContext` and forwards it into its own internal config(env, ..., ctx) call,
 * exactly the way every handler's own separate config(env, env, ctx) call already does.
 * Previously this was the ONE config() call site in the whole codebase that never
 * received a ctx: every handler calls enforceRateLimit() as its very first step, before
 * its own ctx-forwarding config() call, so enforceRateLimit's own internal config() call
 * was the one that actually tripped a stale-cache D1 refresh first (since it runs
 * earliest). Without ctx, that refresh's promise was never registered via
 * ctx.waitUntil — it ran as an untracked, unawaited background promise. In production
 * this is low-risk (the isolate usually outlives it), but in the test runner, where
 * each test's isolated storage is torn down the moment the test ends, a still-pending,
 * untracked D1 read can either fail mid-flight ("Durable Object storage is no longer
 * accessible") or still be touching storage as it's recycled for the NEXT test —
 * corrupting that next test's isolated-storage checkpoint ("Isolated storage failed" /
 * "Failed to pop isolated storage stack frame"). Passing ctx through here lets the
 * SAME test that triggered the refresh track and (via waitOnExecutionContext) fully
 * drain it before that test ends, exactly as already happens for every handler's own
 * direct config() call.
 *
 * PER-ENDPOINT BURST LIMITS (unchanged from before): resolveBurstRule checks
 * cfg.ROUTE_RATE_LIMITS[routePath] first — when present, that rule is both the one
 * enforced AND the one used to build the cache bucket key (keyed by the route path
 * itself rather than the RouteClass), so a per-path override gets its own, fully
 * independent counter rather than sharing a bucket with every other route in its
 * class. A route with no entry in ROUTE_RATE_LIMITS falls back to
 * cfg.RATE_LIMITS[routeClass], bucketed by routeClass exactly as before this change
 * — so every route that doesn't need a custom limit is completely unaffected.
 *
 * Turn budget is unchanged: checked only for a route path listed in
 * cfg.TURN_BUDGETS (identity is per calling student per route, within
 * TURN_WINDOW_SECONDS) — a route with no configured budget is unaffected.
 */

import { checkBurst } from "../cache/rateLimitCache";
import { checkAndIncrementTurn } from "../cache/turnBudget";
import type { Env, RouteClass } from "../env";
import { rateLimited } from "../env";
import { config } from "../config/index";
import type { ConfigSchema, RateLimitRule } from "../config/defaults";
import type { RequestAnalyticsContext } from "../router";

/**
 * Resolves which burst rule applies and which cache bucket it should be keyed
 * under. A routePath present in cfg.ROUTE_RATE_LIMITS always wins over its
 * RouteClass's shared rule — this is the per-endpoint override. When routePath is
 * omitted (legacy call shape) or has no override entry, falls back to the shared
 * RouteClass bucket, exactly matching this function's pre-existing behavior.
 */
function resolveBurstRule(
  cfg: ConfigSchema,
  routeClass: RouteClass,
  routePath?: string
): { rule: RateLimitRule; bucketId: string } {
  if (routePath && routePath in cfg.ROUTE_RATE_LIMITS) {
    return { rule: cfg.ROUTE_RATE_LIMITS[routePath] as RateLimitRule, bucketId: routePath };
  }
  return { rule: cfg.RATE_LIMITS[routeClass], bucketId: routeClass };
}

export async function enforceRateLimit(
  env: Env,
  studentId: string,
  routeClass: RouteClass,
  routePath?: string,
  analytics?: RequestAnalyticsContext,
  ctx?: ExecutionContext
): Promise<void> {
  const cfg = config(env, env as unknown as Record<string, string>, ctx);

  const { rule, bucketId } = resolveBurstRule(cfg, routeClass, routePath);
  const burst = await checkBurst(studentId, bucketId, rule);
  analytics?.noteRateLimit(burst.remaining);
  if (!burst.allowed) {
    throw rateLimited(`rate limit exceeded for ${bucketId}`);
  }

  if (routePath && routePath in cfg.TURN_BUDGETS) {
    const turn = await checkAndIncrementTurn(
      studentId,
      routePath,
      cfg.TURN_BUDGETS,
      cfg.DEFAULT_TURN_BUDGET,
      cfg.TURN_WINDOW_SECONDS
    );
    analytics?.noteTurnBudget(turn.count);
    if (!turn.allowed) {
      throw rateLimited(`turn budget exceeded for ${routePath}`);
    }
  }
}