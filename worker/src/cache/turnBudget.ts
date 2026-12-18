/**
 * cache/turnBudget.ts — "at most N calls to this route per student within
 * TURN_WINDOW_SECONDS." Windowed the same way cache/rateLimitCache.ts does.
 *
 * FIX: previously used the Cloudflare Cache API (`caches.open`), which throws
 * unconditionally on a bare *.workers.dev subdomain. Replaced with the same
 * in-memory Map pattern used throughout cache/*.ts (see cache/idempotency.ts).
 *
 * __resetTurnBudgetStoreForTests (test-only, see cache/testHooks.ts): clears the
 * module-scoped store between test cases, same rationale as
 * cache/rateLimitCache.ts's own reset hook.
 */

export interface TurnCheckResult {
  allowed: boolean;
  count: number;
  maxCalls: number;
}

interface TurnEntry {
  count: number;
  windowStart: number;
  expiresAtMs: number;
}

const store = new Map<string, TurnEntry>();

function sweepExpired(nowMs: number): void {
  if (store.size < 2000) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

export async function checkAndIncrementTurn(
  identityKey: string,
  routePath: string,
  turnBudgets: Readonly<Record<string, number>>,
  defaultBudget: number,
  windowSeconds: number
): Promise<TurnCheckResult> {
  const maxCalls = turnBudgets[routePath] ?? defaultBudget;
  const nowMs = Date.now();
  const windowStart = Math.floor(nowMs / 1000 / windowSeconds);
  const key = `${identityKey}:${routePath}:${windowStart}`;

  sweepExpired(nowMs);

  const existing = store.get(key);
  const count = existing && existing.windowStart === windowStart ? existing.count : 0;

  if (count >= maxCalls) {
    return { allowed: false, count, maxCalls };
  }

  const nextCount = count + 1;
  store.set(key, { count: nextCount, windowStart, expiresAtMs: nowMs + windowSeconds * 1000 });

  return { allowed: true, count: nextCount, maxCalls };
}

/** Test-only: see cache/testHooks.ts. Never called from production code. */
export function __resetTurnBudgetStoreForTests(): void {
  store.clear();
}