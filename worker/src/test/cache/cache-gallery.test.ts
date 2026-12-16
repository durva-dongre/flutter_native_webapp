import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { isLevelKnownEmpty, markLevelEmpty, clearLevelEmpty } from '../../src/cache/galleryLevelCache';
import { getCachedGalleryPage, putCachedGalleryPage, type GalleryCacheKeyParams } from '../../src/cache/galleryPageCache';
import { getCachedGalleryRow, putCachedGalleryRow, invalidateCachedGalleryRow } from '../../src/cache/galleryRowCache';
import type { GalleryPage } from '../../src/db/gallery';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

describe('galleryLevelCache', () => {
  it('marks and checks "exact" grade mode as a round trip', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 900 });
    expect(await isLevelKnownEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 })).toBe(true);
  });

  it('ignores grade entirely under "any" mode', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'any', value }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 900 });
    expect(await isLevelKnownEmpty({ field: 'school', gradeMode: 'any', value, grade: 99 })).toBe(true);
  });

  it('is independent across different fields for the same value', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 900 });
    expect(await isLevelKnownEmpty({ field: 'district', gradeMode: 'exact', value, grade: 5 })).toBe(false);
  });

  it('is independent across different grades under "exact"', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 900 });
    expect(await isLevelKnownEmpty({ field: 'school', gradeMode: 'exact', value, grade: 6 })).toBe(false);
  });

  it('clearLevelEmpty removes the marker', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 900 });
    await clearLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 });
    expect(await isLevelKnownEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 })).toBe(false);
  });

  it('TTL <= 0 makes markLevelEmpty a no-op', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 0 });
    expect(await isLevelKnownEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 })).toBe(false);
  });

  it('expires after the configured TTL', async () => {
    const value = `sch-${crypto.randomUUID()}`;
    await markLevelEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 }, { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 900 });
    vi.advanceTimersByTime(901_000);
    expect(await isLevelKnownEmpty({ field: 'school', gradeMode: 'exact', value, grade: 5 })).toBe(false);
  });
});

function makePage(overrides?: Partial<GalleryPage>): GalleryPage {
  return {
    images: [],
    cursor: null,
    truncated: false,
    matched_level: 'school',
    matched_grade_mode: 'exact',
    fallback_applied: false,
    ...overrides,
  };
}

function baseParams(overrides?: Partial<GalleryCacheKeyParams>): GalleryCacheKeyParams {
  return {
    scopeMode: 'school_grade',
    assignmentId: undefined,
    state: 'mh',
    district: 'pune',
    school: 'sch-1',
    grade: 5,
    limit: 24,
    cursor: null,
    generation: 1,
    ...overrides,
  };
}

describe('galleryPageCache', () => {
  it('round trips a put page', async () => {
    const params = baseParams({ school: `sch-${crypto.randomUUID()}` });
    const page = makePage();
    await putCachedGalleryPage(params, page, { GALLERY_PAGE_CACHE_SECONDS: 86400 });
    expect(await getCachedGalleryPage(params)).toEqual(page);
  });

  it('misses on params never put', async () => {
    const params = baseParams({ school: `sch-${crypto.randomUUID()}` });
    expect(await getCachedGalleryPage(params)).toBeNull();
  });

  it.each([
    ['scopeMode', 'assignment'],
    ['assignmentId', 'CAATA3-U99'],
    ['state', 'kar'],
    ['district', 'bangalore'],
    ['school', 'different-school'],
    ['grade', 6],
    ['limit', 48],
    ['cursor', 10],
    ['generation', 2],
  ] as const)('key completeness: varying %s alone produces a miss', async (field, value) => {
    const baseSchool = `sch-${crypto.randomUUID()}`;
    const params = baseParams({ school: baseSchool });
    await putCachedGalleryPage(params, makePage(), { GALLERY_PAGE_CACHE_SECONDS: 86400 });
    const varied = { ...params, [field]: value } as GalleryCacheKeyParams;
    expect(await getCachedGalleryPage(varied)).toBeNull();
  });

  it('generation bump invalidates the cache entry', async () => {
    const school = `sch-${crypto.randomUUID()}`;
    const params = baseParams({ school, generation: 1 });
    await putCachedGalleryPage(params, makePage(), { GALLERY_PAGE_CACHE_SECONDS: 86400 });
    expect(await getCachedGalleryPage({ ...params, generation: 2 })).toBeNull();
  });

  it('TTL <= 0 makes put a no-op', async () => {
    const params = baseParams({ school: `sch-${crypto.randomUUID()}` });
    await putCachedGalleryPage(params, makePage(), { GALLERY_PAGE_CACHE_SECONDS: 0 });
    expect(await getCachedGalleryPage(params)).toBeNull();
  });

  it('expires after TTL', async () => {
    const params = baseParams({ school: `sch-${crypto.randomUUID()}` });
    await putCachedGalleryPage(params, makePage(), { GALLERY_PAGE_CACHE_SECONDS: 86400 });
    vi.advanceTimersByTime(86400_001 + 1000);
    expect(await getCachedGalleryPage(params)).toBeNull();
  });
});

describe('galleryRowCache', () => {
  it('round trips a put row', async () => {
    const id = `sub-${crypto.randomUUID()}`;
    const row = { url: 'https://x', uploaded: '2026-01-01T00:00:00.000Z', display_name: 'A' };
    await putCachedGalleryRow(id, row, { GALLERY_ROW_CACHE_SECONDS: 86400 });
    expect(await getCachedGalleryRow(id)).toEqual(row);
  });

  it('misses on an unseen id', async () => {
    expect(await getCachedGalleryRow(`never-put-${crypto.randomUUID()}`)).toBeNull();
  });

  it('invalidateCachedGalleryRow clears the entry', async () => {
    const id = `sub-${crypto.randomUUID()}`;
    await putCachedGalleryRow(id, { url: 'https://x', uploaded: 't' }, { GALLERY_ROW_CACHE_SECONDS: 86400 });
    await invalidateCachedGalleryRow(id);
    expect(await getCachedGalleryRow(id)).toBeNull();
  });

  it('invalidating one row does not affect a sibling', async () => {
    const id1 = `sub-1-${crypto.randomUUID()}`;
    const id2 = `sub-2-${crypto.randomUUID()}`;
    await putCachedGalleryRow(id1, { url: 'https://x1', uploaded: 't' }, { GALLERY_ROW_CACHE_SECONDS: 86400 });
    await putCachedGalleryRow(id2, { url: 'https://x2', uploaded: 't' }, { GALLERY_ROW_CACHE_SECONDS: 86400 });
    await invalidateCachedGalleryRow(id1);
    expect(await getCachedGalleryRow(id2)).not.toBeNull();
  });

  it('TTL <= 0 makes put a no-op', async () => {
    const id = `sub-${crypto.randomUUID()}`;
    await putCachedGalleryRow(id, { url: 'https://x', uploaded: 't' }, { GALLERY_ROW_CACHE_SECONDS: 0 });
    expect(await getCachedGalleryRow(id)).toBeNull();
  });
});
