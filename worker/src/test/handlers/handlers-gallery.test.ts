import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeStudentToken, makeScopeToken, makeGalleryRow } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../frappe/mapRequest';
import { upsertGalleryItems } from '../../db/gallery';
import { readJson } from '../support/json';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function getGallery(token: string, query: string, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request(`https://worker.test/gallery${query}`, { headers: { Authorization: `Bearer ${token}` } }),
    testEnv,
    ctx
  );
  await waitOnExecutionContext(ctx);
  return res;
}

function mockProfileScope(testEnv: any) {
  fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
    status: 200,
    body: { state_id: 'MH', district_id: 'Pune', school_id: 'sch-1', grade: '5', assignment_id: null },
  }));
}

describe('GET /gallery query validation', () => {
  it('malformed assignment_id -> 400', async () => {
    fetchMock = installFetchMock();
    mockProfileScope(mergedEnv());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gq1-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?assignment_id=' + encodeURIComponent('bad!id'), testEnv);
    expect(res.status).toBe(400);
  });

  it('malformed grade -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gq2-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?grade=abc', testEnv);
    expect(res.status).toBe(400);
  });

  it('malformed limit -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gq3-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?limit=abc', testEnv);
    expect(res.status).toBe(400);
  });

  it('limit over max is clamped, not rejected', async () => {
    fetchMock = installFetchMock();
    mockProfileScope(mergedEnv());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gq4-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?limit=9999', testEnv);
    expect(res.status).toBe(200);
  });

  it('malformed cursor -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gq5-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?cursor=abc', testEnv);
    expect(res.status).toBe(400);
  });
});

describe('GET /gallery scope resolution', () => {
  it('valid scope_cache_token skips the profile Frappe call', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gs1-${crypto.randomUUID()}`, testEnv);
    const scopeToken = await makeScopeToken({ state: 'mh', district: 'pune', school: 'sch-1', grade: 5, assignmentId: null }, testEnv);
    const res = await getGallery(token, `?scope_cache_token=${scopeToken}`, testEnv);
    expect(res.status).toBe(200);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.getProfileScope)).toBe(0);
  });

  it('invalid scope_cache_token falls through to getProfileScope', async () => {
    fetchMock = installFetchMock();
    mockProfileScope(mergedEnv());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gs2-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?scope_cache_token=garbage-invalid', testEnv);
    expect(res.status).toBe(200);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.getProfileScope)).toBe(1);
  });

  it('query assignment_id wins over profile-derived, normalized', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'sch-1', grade: '5', assignment_id: 'PROFILE-ASSIGN' },
    }));
    await upsertGalleryItems(env.DB, [makeGalleryRow({ assignmentId: 'QUERY-ASSIGN', submissionId: 'galleryqa01' })]);
    const token = await makeStudentToken(`gs3-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?assignment_id=QUERY-ASSIGN', testEnv);
    const body = await readJson(res);
    expect(body.data.assignment_id).toBe('QUERY-ASSIGN');
    expect(body.data.params_source.assignment_id).toBe('query');
  });

  it('absent query and profile assignment_id -> default source, cascade starts at school', async () => {
    fetchMock = installFetchMock();
    mockProfileScope(mergedEnv());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gs4-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '', testEnv);
    const body = await readJson(res);
    expect(body.data.params_source.assignment_id).toBe('default');
  });

  it('full integration: space-containing profile assignment_id matches a row written via the same normalization', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'sch-space', grade: '5', assignment_id: 'Spaceship Assignment-62591' },
    }));
    await upsertGalleryItems(env.DB, [
      makeGalleryRow({ assignmentId: 'Spaceship-Assignment-62591', school: 'sch-space', submissionId: 'galleryspc1' }),
    ]);
    const token = await makeStudentToken(`gs5-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '', testEnv);
    const body = await readJson(res);
    expect(body.data.images.length).toBe(1);
  });

  it('grade: explicit query grade wins over profile', async () => {
    fetchMock = installFetchMock();
    mockProfileScope(mergedEnv());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gs6-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '?grade=9', testEnv);
    const body = await readJson(res);
    expect(body.data.grade).toBe('9');
    expect(body.data.params_source.grade).toBe('query');
  });

  it('response always includes a fresh scope_cache_token', async () => {
    fetchMock = installFetchMock();
    mockProfileScope(mergedEnv());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`gs7-${crypto.randomUUID()}`, testEnv);
    const res = await getGallery(token, '', testEnv);
    const body = await readJson(res);
    expect(typeof body.data.scope_cache_token).toBe('string');
    expect(body.data.scope_cache_token.length).toBeGreaterThan(0);
  });
});
