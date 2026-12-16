/**
 * test/setup.ts — runs before each test via vitest's global beforeEach.
 *
 * Resets the D1 schema/data every test (cheapest way to guarantee no row
 * leaks between tests touching gallery_items or app_config).
 *
 * Module-scoped in-memory caches (idempotency.ts, galleryLevelCache.ts,
 * galleryPageCache.ts, galleryRowCache.ts, profileScope.ts's store,
 * gcsAuth.ts's tokenStore, bqWriter.ts's budgetStore, r2.ts's
 * signingKeyCache) are NOT reset here, deliberately. Tests that depend on
 * one of these must use a unique key (crypto.randomUUID(), etc.) rather than
 * relying on global resets, since no production cache module gets a
 * test-only reset export (deliberate: keeps src/ free of test-only code
 * paths).
 */

import { env } from 'cloudflare:test';
import { beforeEach } from 'vitest';
import { SCHEMA_SQL } from './support/schema';

beforeEach(async () => {
  await env.DB.exec('DROP TABLE IF EXISTS gallery_items;');
  await env.DB.exec('DROP TABLE IF EXISTS app_config;');
  const statements = SCHEMA_SQL.split(';')
    .map((s: string) => s.trim())
    .filter(Boolean);
  for (const stmt of statements) {
    await env.DB.exec(stmt + ';');
  }
});
