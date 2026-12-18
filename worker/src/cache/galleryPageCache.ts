/**
 * cache/galleryPageCache.ts — keyed from EVERY value that affects the query result.
 *
 * FIX: previously used the Cloudflare Cache API (`caches.open`), which throws
 * unconditionally on a bare *.workers.dev subdomain. Replaced with the same
 * in-memory Map pattern used throughout cache/*.ts (see cache/idempotency.ts).
 *
 * __resetGalleryPageCacheForTests (test-only, see cache/testHooks.ts): clears
 * the module-scoped store between test cases, same rationale as the other
 * cache reset hooks in this directory.
 */

import type { GalleryPage } from "../db/gallery";
import type { ConfigSchema } from "../config/defaults";

export interface GalleryCacheKeyParams {
  scopeMode: "assignment" | "school_grade";
  assignmentId?: string;
  state: string;
  district: string;
  school: string;
  grade: number;
  limit: number;
  cursor: number | null;
  generation: number;
}

interface PageEntry {
  page: GalleryPage;
  expiresAtMs: number;
}

const store = new Map<string, PageEntry>();

function sweepExpired(nowMs: number): void {
  if (store.size < 2000) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

function cacheKeyFor(params: GalleryCacheKeyParams): string {
  const parts = [
    params.scopeMode,
    params.assignmentId ?? "-",
    params.state,
    params.district,
    params.school,
    String(params.grade),
    String(params.limit),
    params.cursor === null ? "start" : String(params.cursor),
    String(params.generation),
  ];
  return parts.join("/");
}

export async function getCachedGalleryPage(params: GalleryCacheKeyParams): Promise<GalleryPage | null> {
  const nowMs = Date.now();
  const hit = store.get(cacheKeyFor(params));
  if (!hit || hit.expiresAtMs <= nowMs) return null;
  return hit.page;
}

export async function putCachedGalleryPage(
  params: GalleryCacheKeyParams,
  page: GalleryPage,
  cfg: Pick<ConfigSchema, "GALLERY_PAGE_CACHE_SECONDS">
): Promise<void> {
  if (cfg.GALLERY_PAGE_CACHE_SECONDS <= 0) return;
  const nowMs = Date.now();
  sweepExpired(nowMs);
  store.set(cacheKeyFor(params), { page, expiresAtMs: nowMs + cfg.GALLERY_PAGE_CACHE_SECONDS * 1000 });
}

/** Test-only: see cache/testHooks.ts. Never called from production code. */
export function __resetGalleryPageCacheForTests(): void {
  store.clear();
}