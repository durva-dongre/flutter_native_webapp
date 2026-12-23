import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeStudentToken, FRAPPE_FIXTURES } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../frappe/mapRequest';
import { readJson } from '../support/json';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

describe('POST /profile/get_profile', () => {
  it('P1: happy path returns the Frappe object field-for-field', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({ status: 200, body: FRAPPE_FIXTURES.getProfile }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken('STU-0001', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/profile/get_profile', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: '{}',
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data).toEqual(FRAPPE_FIXTURES.getProfile);
  });

  it('P1b: masked phone is forwarded through unchanged', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({
      status: 200,
      body: { ...FRAPPE_FIXTURES.getProfile, phone: '91******34' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken('STU-0001', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/profile/get_profile', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: '{}',
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    // The Worker performs no masking of its own — whatever Frappe already
    // sent (masked) is passed straight through, verbatim.
    expect(body.data.phone).toBe('91******34');
  });

  it('P1c: null phone (no phone on file) is preserved as null, not dropped', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({
      status: 200,
      body: { ...FRAPPE_FIXTURES.getProfile, phone: null },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken('STU-0001', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/profile/get_profile', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: '{}',
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.phone).toBeNull();
  });

  it('P2: incomplete profile preserves explicit nulls', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({
      status: 200,
      body: { ...FRAPPE_FIXTURES.getProfile, school_id: null, school_name: null },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken('STU-0001', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/profile/get_profile', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: '{}',
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.school_id).toBeNull();
    expect(body.data.school_name).toBeNull();
  });

  it('P3: missing token -> 401', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/profile/get_profile', { method: 'POST', headers: { 'content-type': 'application/json' }, body: '{}' }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/missing bearer token/);
  });

  it('P4: Frappe 404 -> STUDENT_NOT_FOUND', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({
      status: 400,
      body: { error_code: 'student_not_found', message: 'Student STU-0077 not found' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken('STU-0077', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/profile/get_profile', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: '{}',
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(404);
    const body = await readJson(res);
    expect(body.error.code).toBe('STUDENT_NOT_FOUND');
  });

  it('P5: read-class rate limit exceeded', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({ status: 200, body: FRAPPE_FIXTURES.getProfile }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`rl-profile-${crypto.randomUUID()}`, testEnv);
    let lastRes;
    for (let i = 0; i < 61; i++) {
      const ctx = createExecutionContext();
      lastRes = await handleRequest(
        new Request('https://worker.test/profile/get_profile', {
          method: 'POST',
          headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
          body: '{}',
        }),
        testEnv,
        ctx
      );
      await waitOnExecutionContext(ctx);
    }
    expect(lastRes!.status).toBe(429);
  });

  it('P6: analytics.noteFrappeCall wiring', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfile, () => ({ status: 200, body: FRAPPE_FIXTURES.getProfile }));
    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`analytics-profile-${crypto.randomUUID()}`, testEnv);
    const ctx = createExecutionContext();
    await handleRequest(
      new Request('https://worker.test/profile/get_profile', {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
        body: '{}',
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[15]).toBe(FRAPPE_METHODS.getProfile);
  });
});