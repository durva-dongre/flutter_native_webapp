/**
 * cache/galleryLevelCache.ts — "is this one cascade step known to currently have ZERO
 * matching rows" marker, keyed by (field, gradeMode, scopeValue, grade-if-exact).
 *
 * FIX: previously used the Cloudflare Cache API (`caches.open`), which throws
 * unconditionally on a bare *.workers.dev subdomain (no zone/custom domain) — this
 * would crash every /gallery request outright. Replaced with the same in-memory Map
 * pattern used throughout cache/*.ts for this reason (see cache/idempotency.ts,
 * cache/rateLimitCache.ts, cache/turnBudget.ts). Best-effort, per-isolate — exactly
 * matches this cache's own stated semantics (a bounded-staleness "no" answer, never a
 * correctness requirement).
 *
 * __resetGalleryLevelCacheForTests (test-only, see cache/testHooks.ts): clears the
 * module-scoped store between test cases, same rationale as the other cache reset
 * hooks in this directory.
 */

import type { ConfigSchema } from "../config/defaults";
import type { GalleryScopeField } from "../config/defaults";

export interface LevelEmptyKeyParams {
  field: GalleryScopeField;
  gradeMode: "exact" | "any";
  value: string;
  grade?: number;
}

interface EmptyMarkerEntry {
  expiresAtMs: number;
}

const store = new Map<string, EmptyMarkerEntry>();

function sweepExpired(nowMs: number): void {
  if (store.size < 2000) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

function levelCacheKey(params: LevelEmptyKeyParams): string {
  const parts = [
    params.field,
    params.gradeMode,
    params.value,
    params.gradeMode === "exact" ? String(params.grade ?? "-") : "-",
  ];
  return parts.join("/");
}

export async function isLevelKnownEmpty(params: LevelEmptyKeyParams): Promise<boolean> {
  const nowMs = Date.now();
  const hit = store.get(levelCacheKey(params));
  return !!hit && hit.expiresAtMs > nowMs;
}

export async function markLevelEmpty(
  params: LevelEmptyKeyParams,
  cfg: Pick<ConfigSchema, "GALLERY_LEVEL_EMPTY_CACHE_SECONDS">
): Promise<void> {
  if (cfg.GALLERY_LEVEL_EMPTY_CACHE_SECONDS <= 0) return;
  const nowMs = Date.now();
  sweepExpired(nowMs);
  store.set(levelCacheKey(params), { expiresAtMs: nowMs + cfg.GALLERY_LEVEL_EMPTY_CACHE_SECONDS * 1000 });
}

export async function clearLevelEmpty(params: LevelEmptyKeyParams): Promise<void> {
  store.delete(levelCacheKey(params));
}

/** Test-only: see cache/testHooks.ts. Never called from production code. */
export function __resetGalleryLevelCacheForTests(): void {
  store.clear();
}