/**
 * cache/galleryRowCache.ts — keyed by submission_id alone.
 *
 * FIX: previously used the Cloudflare Cache API (`caches.open`), which throws
 * unconditionally on a bare *.workers.dev subdomain. Replaced with the same
 * in-memory Map pattern used throughout cache/*.ts (see cache/idempotency.ts).
 *
 * __resetGalleryRowCacheForTests (test-only, see cache/testHooks.ts): clears the
 * module-scoped store between test cases, same rationale as the other cache
 * reset hooks in this directory.
 */

import type { ConfigSchema } from "../config/defaults";

export interface CachedGalleryRow {
  url: string;
  uploaded: string;
  display_name?: string;
}

interface RowEntry {
  row: CachedGalleryRow;
  expiresAtMs: number;
}

const store = new Map<string, RowEntry>();

function sweepExpired(nowMs: number): void {
  if (store.size < 5000) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

export async function getCachedGalleryRow(submissionId: string): Promise<CachedGalleryRow | null> {
  const nowMs = Date.now();
  const hit = store.get(submissionId);
  if (!hit || hit.expiresAtMs <= nowMs) return null;
  return hit.row;
}

export async function putCachedGalleryRow(
  submissionId: string,
  row: CachedGalleryRow,
  cfg: Pick<ConfigSchema, "GALLERY_ROW_CACHE_SECONDS">
): Promise<void> {
  if (cfg.GALLERY_ROW_CACHE_SECONDS <= 0) return;
  const nowMs = Date.now();
  sweepExpired(nowMs);
  store.set(submissionId, { row, expiresAtMs: nowMs + cfg.GALLERY_ROW_CACHE_SECONDS * 1000 });
}

export async function invalidateCachedGalleryRow(submissionId: string): Promise<void> {
  store.delete(submissionId);
}

/** Test-only: see cache/testHooks.ts. Never called from production code. */
export function __resetGalleryRowCacheForTests(): void {
  store.clear();
}