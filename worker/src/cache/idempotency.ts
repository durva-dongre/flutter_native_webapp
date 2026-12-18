/**
 * cache/idempotency.ts — every write takes idempotency_key, unique per action-attempt.
 * The same key sent twice performs the work once and returns the first result again,
 * with "repeat": true.
 *
 * FIX: previously used the Cloudflare Cache API (`caches.open`), which is only
 * reliably available on Workers served from a custom domain on a zone — on a bare
 * *.workers.dev subdomain it throws a plain, unhandled exception on every call,
 * which surfaced as a bare 500 "Internal server error" on every write route
 * (submit_video_watched, submit_quiz, ...) with no detail, before the Frappe call
 * ever ran.
 *
 * Replaced with a plain in-memory Map, module-scoped so it persists for the
 * lifetime of the isolate (typically minutes to a few hours) — no binding, no
 * table, no migration needed. This is intentionally NOT durable across isolate
 * restarts or shared across concurrent isolates at the edge: idempotency here is
 * a best-effort "don't double-submit on a flaky retry/double-tap" guard, not a
 * strict exactly-once guarantee, so an isolate recycling and losing its cache
 * occasionally is an acceptable trade next to the previous behavior (hard 500 on
 * every single write request).
 *
 * Expired entries are swept lazily on each call rather than via any background
 * timer, so this file needs no cron/alarm wiring.
 *
 * __resetIdempotencyStoreForTests (test-only, see cache/testHooks.ts): clears the
 * module-scoped store between test cases so state from one test can never leak
 * into another sharing the same isolate.
 */

export interface IdempotentResult<T> {
  result: T;
  repeat: boolean;
}

interface CacheEntry {
  result: unknown;
  expiresAtMs: number;
}

const store = new Map<string, CacheEntry>();

function sweepExpired(nowMs: number): void {
  // Cheap bound: only sweep when the map has grown past a small threshold, so
  // normal-traffic calls don't pay an O(n) scan every single time.
  if (store.size < 500) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

export async function withIdempotency<T>(
  route: string,
  studentId: string,
  idempotencyKey: string,
  ttlSeconds: number,
  fn: () => Promise<T>
): Promise<IdempotentResult<T>> {
  const cacheKey = `${route}:${studentId}:${idempotencyKey}`;
  const nowMs = Date.now();

  sweepExpired(nowMs);

  const existing = store.get(cacheKey);
  if (existing && existing.expiresAtMs > nowMs) {
    return { result: existing.result as T, repeat: true };
  }

  const result = await fn();

  store.set(cacheKey, { result, expiresAtMs: nowMs + ttlSeconds * 1000 });
  return { result, repeat: false };
}

/** Test-only: see cache/testHooks.ts. Never called from production code. */
export function __resetIdempotencyStoreForTests(): void {
  store.clear();
}