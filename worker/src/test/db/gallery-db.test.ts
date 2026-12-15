import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { env } from 'cloudflare:test';
import {
  normalizeScopeValue,
  normalizeAssignmentIdForScope,
  fetchGalleryPage,
  upsertGalleryItems,
  setGalleryItemVisibility,
  fetchKnownSubmissionIds,
  type GalleryQuery,
} from '../../src/db/gallery';
import * as galleryRowCache from '../../src/cache/galleryRowCache';
import { DEFAULT_CONFIG } from '../../src/config/defaults';
import { baseEnv, makeGalleryRow } from '../support/fixtures';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
  vi.restoreAllMocks();
});

const testEnv = baseEnv();

function cfgFor(overrides?: Partial<typeof DEFAULT_CONFIG>) {
  return { ...DEFAULT_CONFIG, ...overrides };
}

function baseQuery(overrides?: Partial<GalleryQuery>): GalleryQuery {
  return {
    assignmentId: undefined,
    state: 'mh',
    district: 'pune',
    school: 'sch-1',
    grade: 5,
    cursor: null,
    limit: 24,
    ...overrides,
  };
}

describe('normalizeScopeValue / normalizeAssignmentIdForScope', () => {
  it('trims and lowercases', () => {
    expect(normalizeScopeValue('  Pune  ')).toBe('pune');
  });

  it('F3 regression: collapses a space to a dash', () => {
    expect(normalizeAssignmentIdForScope('Spaceship Assignment-62591')).toBe('Spaceship-Assignment-62591');
  });

  it('strips leading/trailing dashes after trim', () => {
    expect(normalizeAssignmentIdForScope('  --CAATA3--  ')).toBe('CAATA3');
  });

  it('returns undefined for null', () => {
    expect(normalizeAssignmentIdForScope(null)).toBeUndefined();
  });

  it('returns undefined for empty string', () => {
    expect(normalizeAssignmentIdForScope('')).toBeUndefined();
  });

  it('returns undefined for whitespace-only input', () => {
    expect(normalizeAssignmentIdForScope('   ')).toBeUndefined();
  });

  it('write/read agreement: a normalized assignment id written via upsert is found via the same normalization on read', async () => {
    const normalized = normalizeAssignmentIdForScope('Spaceship Assignment-62591')!;
    await upsertGalleryItems(
      env.DB,
      [makeGalleryRow({ assignmentId: normalized, submissionId: 'abcdef23456' })]
    );
    const page = await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor(),
      baseQuery({ assignmentId: normalizeAssignmentIdForScope('Spaceship Assignment-62591') }),
      testEnv
    );
    expect(page.images.length).toBe(1);
  });
});

describe('fetchGalleryPage cascade walk', () => {
  it('hits step 1 (assignment_id, exact)', async () => {
    await upsertGalleryItems(env.DB, [makeGalleryRow({ assignmentId: 'CAATA3-U01-A01', grade: 5, submissionId: 'abcdef234561' })]);
    const page = await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor(),
      baseQuery({ assignmentId: 'CAATA3-U01-A01', grade: 5 }),
      testEnv
    );
    expect(page.matched_level).toBe('assignment_id');
    expect(page.matched_grade_mode).toBe('exact');
    expect(page.fallback_applied).toBe(false);
    expect(page.images.length).toBe(1);
  });

  it('falls back to step 2 (school, exact) when step 1 is empty', async () => {
    await upsertGalleryItems(env.DB, [
      makeGalleryRow({ assignmentId: 'OTHER-ASSIGNMENT', school: 'sch-1', grade: 5, submissionId: 'abcdef234562' }),
    ]);
    const page = await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor(),
      baseQuery({ assignmentId: 'CAATA3-U01-A01', school: 'sch-1', grade: 5 }),
      testEnv
    );
    expect(page.matched_level).toBe('school');
    expect(page.matched_grade_mode).toBe('exact');
    expect(page.fallback_applied).toBe(true);
  });

  it('falls back further to school/any when school/exact is also empty', async () => {
    await upsertGalleryItems(env.DB, [
      makeGalleryRow({ assignmentId: 'OTHER', school: 'sch-1', grade: 7, submissionId: 'abcdef234563' }),
    ]);
    const page = await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor(),
      baseQuery({ assignmentId: 'CAATA3-U01-A01', school: 'sch-1', grade: 5 }),
      testEnv
    );
    expect(page.matched_level).toBe('school');
    expect(page.matched_grade_mode).toBe('any');
    expect(page.images.length).toBe(1);
  });

  it('returns matched_level "none" when every step is empty', async () => {
    const page = await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor(),
      baseQuery({ assignmentId: 'NOPE', school: 'nope-school', district: 'nope-d', state: 'nope-s', grade: 5 }),
      testEnv
    );
    expect(page.matched_level).toBe('none');
    expect(page.images).toEqual([]);
    expect(page.cursor).toBeNull();
    expect(page.truncated).toBe(false);
    expect(page.fallback_applied).toBe(true);
  });

  it('GALLERY_FALLBACK_ENABLED:false only tries the first step, exactly one D1 query', async () => {
    await upsertGalleryItems(env.DB, [
      makeGalleryRow({ assignmentId: 'OTHER', school: 'sch-1', grade: 5, submissionId: 'abcdef234564' }),
    ]);
    const prepareSpy = vi.spyOn(env.DB, 'prepare');
    const page = await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor({ GALLERY_FALLBACK_ENABLED: false }),
      baseQuery({ assignmentId: 'CAATA3-U01-A01', school: 'sch-1', grade: 5 }),
      testEnv
    );
    expect(page.matched_level).toBe('none');
    expect(prepareSpy).toHaveBeenCalledTimes(1);
    prepareSpy.mockRestore();
  });

  it('skips a step with no resolvable scope value, issuing zero D1 queries for it', async () => {
    const prepareSpy = vi.spyOn(env.DB, 'prepare');
    await fetchGalleryPage(
      env.DB,
      testEnv,
      cfgFor(),
      baseQuery({ assignmentId: undefined, school: 'nope', district: 'nope', state: 'nope' }),
      testEnv
    );
    // Only school/exact, school/any, district/exact, district/any, state/exact, state/any = 6 queries;
    // assignment_id step is skipped with zero queries.
    expect(prepareSpy).toHaveBeenCalledTimes(6);
    prepareSpy.mockRestore();
  });

  it('caches an empty step and skips D1 on the next identical request, still proceeding to find a row at the next step', async () => {
    await upsertGalleryItems(env.DB, [
      makeGalleryRow({ assignmentId: 'OTHER', school: 'sch-unique', grade: 5, submissionId: 'abcdef234565' }),
    ]);
    const query = baseQuery({ assignmentId: 'MISSING-ASSIGN', school: 'sch-unique', grade: 5 });

    const first = await fetchGalleryPage(env.DB, testEnv, cfgFor(), query, testEnv);
    expect(first.matched_level).toBe('school');

    const prepareSpy = vi.spyOn(env.DB, 'prepare');
    const second = await fetchGalleryPage(env.DB, testEnv, cfgFor(), query, testEnv);
    expect(second.matched_level).toBe('school');
    // Only the school-level query should run (assignment_id step is cached empty).
    expect(prepareSpy).toHaveBeenCalledTimes(1);
    prepareSpy.mockRestore();
  });
});

describe('rowsToPage pagination (via fetchGalleryPage)', () => {
  it('returns all rows with no truncation when rows == limit', async () => {
    const rows = Array.from({ length: 24 }, (_, i) =>
      makeGalleryRow({ assignmentId: 'PAGINATE-A', submissionId: `abcdef2345${i.toString().padStart(2, '0')}`.slice(0, 16) })
    );
    await upsertGalleryItems(env.DB, rows);
    const page = await fetchGalleryPage(env.DB, testEnv, cfgFor(), baseQuery({ assignmentId: 'PAGINATE-A', limit: 24 }), testEnv);
    expect(page.images.length).toBe(24);
    expect(page.truncated).toBe(false);
    expect(page.cursor).toBeNull();
  });

  it('truncates and sets cursor when rows exceed limit', async () => {
    const rows = Array.from({ length: 25 }, (_, i) =>
      makeGalleryRow({
        assignmentId: 'PAGINATE-B',
        submissionId: `b${i.toString().padStart(9, '0')}`,
        promotedAt: 1730800000 + i,
      })
    );
    await upsertGalleryItems(env.DB, rows);
    const page = await fetchGalleryPage(env.DB, testEnv, cfgFor(), baseQuery({ assignmentId: 'PAGINATE-B', limit: 24 }), testEnv);
    expect(page.images.length).toBe(24);
    expect(page.truncated).toBe(true);
    expect(page.cursor).toBe(24);
  });
});

describe('toSignedImages row cache interplay', () => {
  it('uses the row cache on a hit, skipping r2SignGetDirect', async () => {
    const submissionId = `cached-${crypto.randomUUID()}`.slice(0, 16);
    await upsertGalleryItems(env.DB, [makeGalleryRow({ assignmentId: 'CACHE-A', submissionId })]);
    await galleryRowCache.putCachedGalleryRow(
      submissionId,
      { url: 'https://cached-url', uploaded: '2020-01-01T00:00:00.000Z', display_name: 'Cached' },
      { GALLERY_ROW_CACHE_SECONDS: 86400 }
    );

    const page = await fetchGalleryPage(env.DB, testEnv, cfgFor(), baseQuery({ assignmentId: 'CACHE-A' }), testEnv);
    expect(page.images[0]?.url).toBe('https://cached-url');
  });

  it('output has points, not score, and no internal ids leaked', async () => {
    await upsertGalleryItems(env.DB, [makeGalleryRow({ assignmentId: 'SHAPE-A', score: 10, submissionId: 'shapeabc1234' })]);
    const page = await fetchGalleryPage(env.DB, testEnv, cfgFor(), baseQuery({ assignmentId: 'SHAPE-A' }), testEnv);
    const image = page.images[0];
    expect(image?.points).toBe(10);
    expect(image).not.toHaveProperty('score');
    expect(image).not.toHaveProperty('submission_id');
    expect(image).not.toHaveProperty('object_key');
  });
});

describe('upsertGalleryItems batching', () => {
  it('does not call db.batch for zero rows', async () => {
    const batchSpy = vi.spyOn(env.DB, 'batch');
    await upsertGalleryItems(env.DB, []);
    expect(batchSpy).not.toHaveBeenCalled();
    batchSpy.mockRestore();
  });

  it('calls db.batch once for exactly 50 rows', async () => {
    const batchSpy = vi.spyOn(env.DB, 'batch');
    const rows = Array.from({ length: 50 }, (_, i) =>
      makeGalleryRow({ assignmentId: 'BATCH-50', submissionId: `c${i.toString().padStart(9, '0')}` })
    );
    await upsertGalleryItems(env.DB, rows);
    expect(batchSpy).toHaveBeenCalledTimes(1);
    batchSpy.mockRestore();
  });

  it('calls db.batch twice for 51 rows (50 then 1)', async () => {
    const batchSpy = vi.spyOn(env.DB, 'batch');
    const rows = Array.from({ length: 51 }, (_, i) =>
      makeGalleryRow({ assignmentId: 'BATCH-51', submissionId: `d${i.toString().padStart(9, '0')}` })
    );
    await upsertGalleryItems(env.DB, rows);
    expect(batchSpy).toHaveBeenCalledTimes(2);
    batchSpy.mockRestore();
  });

  it('second write wins on conflicting submission_id', async () => {
    await upsertGalleryItems(env.DB, [makeGalleryRow({ submissionId: 'conflictid1', score: 5 })]);
    await upsertGalleryItems(env.DB, [makeGalleryRow({ submissionId: 'conflictid1', score: 9 })]);
    const row = await env.DB.prepare(`SELECT score FROM gallery_items WHERE submission_id = ?1`)
      .bind('conflictid1')
      .first<{ score: number }>();
    expect(row?.score).toBe(9);
  });
});

describe('setGalleryItemVisibility', () => {
  it('sets visible to false', async () => {
    await upsertGalleryItems(env.DB, [makeGalleryRow({ submissionId: 'visibleid01' })]);
    await setGalleryItemVisibility(env.DB, 'visibleid01', false);
    const row = await env.DB.prepare(`SELECT visible FROM gallery_items WHERE submission_id = ?1`)
      .bind('visibleid01')
      .first<{ visible: number }>();
    expect(row?.visible).toBe(0);
  });

  it('sets visible to true', async () => {
    await upsertGalleryItems(env.DB, [makeGalleryRow({ submissionId: 'visibleid02' })]);
    await setGalleryItemVisibility(env.DB, 'visibleid02', true);
    const row = await env.DB.prepare(`SELECT visible FROM gallery_items WHERE submission_id = ?1`)
      .bind('visibleid02')
      .first<{ visible: number }>();
    expect(row?.visible).toBe(1);
  });
});

describe('fetchKnownSubmissionIds', () => {
  it('filters by since', async () => {
    await upsertGalleryItems(env.DB, [
      makeGalleryRow({ submissionId: 'sinceidone1', promotedAt: 100 }),
      makeGalleryRow({ submissionId: 'sinceidtwo2', promotedAt: 200 }),
      makeGalleryRow({ submissionId: 'sinceidthr3', promotedAt: 300 }),
    ]);
    const page = await fetchKnownSubmissionIds(env.DB, 150, null, 500);
    expect(page.ids.sort()).toEqual(['sinceidthr3', 'sinceidtwo2'].sort());
  });

  it('clamps limit to the server-side max of 500', async () => {
    const rows = Array.from({ length: 501 }, (_, i) =>
      makeGalleryRow({ submissionId: `e${i.toString().padStart(9, '0')}`, promotedAt: 1000 + i })
    );
    await upsertGalleryItems(env.DB, rows);
    const page = await fetchKnownSubmissionIds(env.DB, 0, null, 10000);
    expect(page.ids.length).toBeLessThanOrEqual(500);
    expect(page.nextCursor).not.toBeNull();
  });

  it('orders by (promoted_at ASC, submission_id ASC) regardless of insertion order', async () => {
    await upsertGalleryItems(env.DB, [makeGalleryRow({ submissionId: 'orderidccc3', promotedAt: 100 })]);
    await upsertGalleryItems(env.DB, [makeGalleryRow({ submissionId: 'orderidaaa1', promotedAt: 50 })]);
    const page = await fetchKnownSubmissionIds(env.DB, 0, null, 500);
    const idxA = page.ids.indexOf('orderidaaa1');
    const idxC = page.ids.indexOf('orderidccc3');
    expect(idxA).toBeLessThan(idxC);
  });

  it('truncates correctly when exactly limit+1 rows are available', async () => {
    const rows = Array.from({ length: 6 }, (_, i) =>
      makeGalleryRow({ submissionId: `f${i.toString().padStart(9, '0')}`, promotedAt: 2000 + i })
    );
    await upsertGalleryItems(env.DB, rows);
    const page = await fetchKnownSubmissionIds(env.DB, 2000, null, 5);
    expect(page.ids.length).toBe(5);
    expect(page.nextCursor).toBe(5);
  });

  it('does not truncate when exactly limit rows are available', async () => {
    const rows = Array.from({ length: 5 }, (_, i) =>
      makeGalleryRow({ submissionId: `g${i.toString().padStart(9, '0')}`, promotedAt: 3000 + i })
    );
    await upsertGalleryItems(env.DB, rows);
    const page = await fetchKnownSubmissionIds(env.DB, 3000, null, 5);
    expect(page.ids.length).toBe(5);
    expect(page.nextCursor).toBeNull();
  });
});
