/**
 * test/setup.ts — runs before each test via vitest's global beforeEach.
 *
 * Two things must be reset before every single test case, not just once per
 * file, because the Workers test pool can reuse the same isolate (and
 * therefore the same module-level state) across many test cases:
 *
 *   1. Every module-scoped in-memory cache Map (idempotency, burst-limit,
 *      turn-budget, gallery row/page/level-empty) plus config/index.ts's own
 *      D1-refresh cache state — see cache/testHooks.ts for why these exist
 *      as plain module-level state and why they must be cleared here.
 *      Without this, a burst-limit or idempotency key reused (even
 *      coincidentally) across two unrelated tests in the same file can
 *      cause one test's state to silently determine another's outcome.
 *   2. The D1 schema — dropped and recreated so no row written by one test
 *      leaks into another's assertions.
 *
 * Order matters, and is now a real dependency rather than just a preference:
 * resetAllInMemoryCachesForTests() is AWAITED before the D1 reset runs. This
 * is the fix for the "Isolated storage failed" / "Failed to pop isolated
 * storage stack frame" corruption that was previously surfacing on unrelated
 * tests (config.test.ts, handlers-chat.test.ts, handlers-telemetry.test.ts,
 * rateLimitUtil.test.ts in one observed run): config/index.ts's own
 * __resetConfigCacheForTests is now async and, when awaited, fully drains any
 * D1 refresh still in flight from a PRIOR test before returning. Without that
 * await, a stale refresh could still be reading from D1 at the exact moment
 * this hook's own DROP TABLE / CREATE TABLE ran for the NEXT test, racing
 * against its own schema change and corrupting that test's isolated-storage
 * checkpoint. See cache/testHooks.ts and config/index.ts for the full
 * explanation.
 *
 * The D1 reset is the part every test actually depends on for correctness
 * (fresh schema each time), so it still runs unconditionally even if the
 * in-memory cache reset throws — resetAllInMemoryCachesForTests is wrapped in
 * its own try/catch here as a second, belt-and-suspenders layer on top of the
 * swallowing each individual reset hook already does internally (see
 * cache/testHooks.ts's own docblock for why that function is defensive
 * internally too).
 */

import { env } from 'cloudflare:test';
import { beforeEach } from 'vitest';
import { SCHEMA_SQL } from './support/schema';
import { resetAllInMemoryCachesForTests } from '../cache/testHooks';

beforeEach(async () => {
  try {
    await resetAllInMemoryCachesForTests();
  } catch (err) {
    console.error('[test/setup] resetAllInMemoryCachesForTests threw — continuing with D1 reset anyway', err);
  }

  const db = (env as unknown as { DB: D1Database }).DB;
  await db.exec('DROP TABLE IF EXISTS gallery_items;');
  await db.exec('DROP TABLE IF EXISTS app_config;');
  const statements = SCHEMA_SQL.split(';')
    .map((s: string) => s.replace(/\s+/g, ' ').trim())
    .filter(Boolean);
  for (const stmt of statements) {
    await db.exec(stmt + ';');
  }
});