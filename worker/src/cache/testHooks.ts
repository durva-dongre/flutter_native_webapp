/**
 * cache/testHooks.ts — test-only reset hooks for every module-scoped in-memory
 * Map used as a cache across this codebase (cache/*.ts), PLUS config/index.ts's
 * own D1-refresh cache (see that file's own docblock for why it needed the same
 * treatment). Production code never imports or calls these; only test/setup.ts
 * does, once before every test.
 *
 * WHY THIS EXISTS: every cache/*.ts file intentionally uses a bare
 * module-level `Map` (not a per-request object) so it persists for the
 * lifetime of the isolate in production — see each file's own docblock. In
 * the test runner, however, the same isolate (and therefore the same Map) is
 * reused across many unrelated test cases within one file, and sometimes
 * across files that share a worker pool. Without an explicit reset, state
 * written by one test (a burst-limit counter, a turn-budget counter, an
 * idempotency-cached result, a cached gallery row/page/level-empty marker,
 * or a stale config override) silently leaks into a later, unrelated test
 * and can cause both false failures and false passes.
 *
 * Each cache file exports its own narrow `__reset<Name>ForTests()` function.
 * Every one of these is SYNCHRONOUS except config/index.ts's
 * __resetConfigCacheForTests, which is now ASYNC (see that file's own
 * docblock, "FIX (this revision)"): it must await any D1 refresh currently in
 * flight before dropping its cached reference, so a stale refresh begun by a
 * PRIOR test can never still be touching D1 when the NEXT test's beforeEach
 * (test/setup.ts) drops and recreates the D1 schema out from under it — that
 * exact race was the root cause of the "Isolated storage failed" / "Failed to
 * pop isolated storage stack frame" corruption observed surfacing on
 * unrelated tests (config.test.ts, handlers-chat.test.ts,
 * handlers-telemetry.test.ts, rateLimitUtil.test.ts in one such run).
 *
 * Each import below is wrapped so that a single missing/misnamed export can
 * never take down test/setup.ts's whole beforeEach — in the Workers test
 * pool, a throw inside beforeEach corrupts that test's isolated-storage
 * checkpoint for the rest of the file (surfacing as "Isolated storage
 * failed" / spurious 500s on completely unrelated tests), which is far worse
 * than one cache silently not being reset. If a reset function is ever
 * missing, that failure mode should show up as an actual broken test
 * assertion elsewhere (stale cache leaking between tests), not as a
 * whole-file crash.
 */

import { __resetIdempotencyStoreForTests } from "./idempotency";
import { __resetRateLimitStoreForTests } from "./rateLimitCache";
import { __resetTurnBudgetStoreForTests } from "./turnBudget";
import { __resetGalleryRowCacheForTests } from "./galleryRowCache";
import { __resetGalleryPageCacheForTests } from "./galleryPageCache";
import { __resetGalleryLevelCacheForTests } from "./galleryLevelCache";
import { __resetConfigCacheForTests } from "../config/index";

function safeReset(name: string, fn: (() => void) | undefined): void {
  if (typeof fn !== "function") {
    console.error(
      `[testHooks] reset hook "${name}" is missing or not a function — skipping, cache state may leak between tests`
    );
    return;
  }
  try {
    fn();
  } catch (err) {
    console.error(`[testHooks] reset hook "${name}" threw — skipping`, err);
  }
}

/**
 * Async counterpart to safeReset, for a reset hook that returns a Promise (today,
 * only __resetConfigCacheForTests). Awaits it so the caller can rely on the reset
 * having fully settled — including having drained any in-flight D1 refresh — before
 * proceeding to the next step (test/setup.ts's own D1 DROP/CREATE). Failures are
 * swallowed for the same reason safeReset swallows them: a throw here must never
 * corrupt an unrelated test's beforeEach.
 */
async function safeResetAsync(name: string, fn: (() => Promise<void>) | undefined): Promise<void> {
  if (typeof fn !== "function") {
    console.error(
      `[testHooks] reset hook "${name}" is missing or not a function — skipping, cache state may leak between tests`
    );
    return;
  }
  try {
    await fn();
  } catch (err) {
    console.error(`[testHooks] reset hook "${name}" threw — skipping`, err);
  }
}

/**
 * Resets every module-scoped in-memory cache before a test. ASYNC: callers (today,
 * only test/setup.ts) must await this, because __resetConfigCacheForTests itself is
 * async and must fully settle — draining any in-flight D1 refresh from a prior test
 * — before the caller goes on to reset the D1 schema itself. Every other reset hook
 * here remains synchronous internally; only the orchestrating function's own
 * signature changed, to async, to accommodate the one hook that needs to await
 * something.
 */
export async function resetAllInMemoryCachesForTests(): Promise<void> {
  safeReset("__resetIdempotencyStoreForTests", __resetIdempotencyStoreForTests);
  safeReset("__resetRateLimitStoreForTests", __resetRateLimitStoreForTests);
  safeReset("__resetTurnBudgetStoreForTests", __resetTurnBudgetStoreForTests);
  safeReset("__resetGalleryRowCacheForTests", __resetGalleryRowCacheForTests);
  safeReset("__resetGalleryPageCacheForTests", __resetGalleryPageCacheForTests);
  safeReset("__resetGalleryLevelCacheForTests", __resetGalleryLevelCacheForTests);
  await safeResetAsync("__resetConfigCacheForTests", __resetConfigCacheForTests);
}