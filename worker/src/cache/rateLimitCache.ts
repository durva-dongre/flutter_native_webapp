// worker/src/cache/rateLimitCache.ts

import type { RateLimitRule } from "../config/defaults";

export interface BurstCheckResult {
  allowed: boolean;
  remaining: number;
}

interface CounterEntry {
  count: number;
  windowStart: number;
  expiresAtMs: number;
}

const store = new Map<string, CounterEntry>();

function sweepExpired(nowMs: number): void {
  if (store.size < 2000) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

export async function checkBurst(
  key: string,
  bucketId: string,
  rule: RateLimitRule
): Promise<BurstCheckResult> {
  const nowMs = Date.now();
  const windowStart = Math.floor(nowMs / 1000 / rule.windowSeconds);
  const cacheKey = `${bucketId}:${key}:${windowStart}`;

  sweepExpired(nowMs);

  const existing = store.get(cacheKey);
  const count = existing && existing.windowStart === windowStart ? existing.count : 0;

  if (count >= rule.max) {
    return { allowed: false, remaining: 0 };
  }

  const nextCount = count + 1;
  store.set(cacheKey, {
    count: nextCount,
    windowStart,
    expiresAtMs: nowMs + rule.windowSeconds * 1000,
  });

  return { allowed: true, remaining: Math.max(rule.max - nextCount, 0) };
}

/** Test-only: see cache/testHooks.ts. Never called from production code. */
export function __resetRateLimitStoreForTests(): void {
  store.clear();
}