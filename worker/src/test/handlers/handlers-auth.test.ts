import { describe, it, expect, vi, afterEach } from 'vitest';
import { readJson } from '../support/json';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { verifySessionToken } from '../../auth/sessionToken';
import { baseEnv, makeMagicLink, makeExpiredMagicLink, makeTamperedMagicLinkCode, makePhoneToken, makeExpiredPhoneToken, makeStudentToken, FRAPPE_FIXTURES } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../frappe/mapRequest';



let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function postJson(url: string, body: unknown, headers?: Record<string, string>) {
  return new Request(`https://worker.test${url}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', ...(headers ?? {}) },
    body: JSON.stringify(body),
  });
}

describe('POST /auth/redeem', () => {
  it('A1: single student happy path', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: FRAPPE_FIXTURES.redeemMagicLink }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543210' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    const phoneClaims = await verifySessionToken(body.data.phone_token, 'phone', testEnv);
    expect(phoneClaims).toEqual({ phone: '919876543210' });
    expect(body.data.active_student_id).toBe('STU-0001');
    const studentClaims = await verifySessionToken(body.data.students[0].token, 'student', testEnv);
    expect(studentClaims).toEqual({ sid: 'STU-0001' });
    expect(body.data).not.toHaveProperty('token');
  });

  it('A2: multi-sibling', async () => {
    fetchMock = installFetchMock();
    const students = [
      { ...FRAPPE_FIXTURES.redeemMagicLink.students[0], student_id: 's1' },
      { ...FRAPPE_FIXTURES.redeemMagicLink.students[0], student_id: 's2' },
      { ...FRAPPE_FIXTURES.redeemMagicLink.students[0], student_id: 's3' },
    ];
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: { students } }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543211' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.students).toHaveLength(3);
    expect(body.data.active_student_id).toBe('s1');
  });

  it('A3: completed_activities passthrough', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({
      status: 200,
      body: { students: [{ ...FRAPPE_FIXTURES.redeemMagicLink.students[0], completed_activities: ['video', 'quiz'] }] },
    }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543212' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.students[0].completed_activities).toEqual(['video', 'quiz']);
  });

  it('A4: completed_activities empty array is preserved, not omitted', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({
      status: 200,
      body: { students: [{ ...FRAPPE_FIXTURES.redeemMagicLink.students[0], completed_activities: [] }] },
    }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543213' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.students[0].completed_activities).toEqual([]);
  });

  it('A5: dest echoed', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: FRAPPE_FIXTURES.redeemMagicLink }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543214', destType: 'feedback', destId: 'SUB-0503' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.dest).toBe('feedback:SUB-0503');
  });

  it('A6: dest later, no id', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: FRAPPE_FIXTURES.redeemMagicLink }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543215', destType: 'later' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.dest).toBe('later');
  });

  it('A7: dest home (default) produces no dest key', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: FRAPPE_FIXTURES.redeemMagicLink }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543216' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data).not.toHaveProperty('dest');
  });

  it('A8: missing code -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', {}), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('code missing');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.redeemMagicLink)).toBe(0);
  });

  it('A9: code as a number -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code: 123 }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(400);
  });

  it('A10: invalid signature -> 401', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const validCode = await makeMagicLink(testEnv, { phone: '919876543217' });
    const tampered = makeTamperedMagicLinkCode(validCode);
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code: tampered }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/does not verify/);
  });

  it('A11: expired magic link -> 401', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const code = await makeExpiredMagicLink(testEnv, { phone: '919876543218' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/expired/);
  });

  it('A12: Frappe returns empty students -> 404 STUDENT_NOT_FOUND', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: { students: [] } }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543219' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(404);
    const body = await readJson(res);
    expect(body.error.code).toBe('STUDENT_NOT_FOUND');
  });

  it('A18: Frappe 500s -> 502 UPSTREAM_ERROR', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 500 }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543220' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(502);
    const body = await readJson(res);
    expect(body.error.code).toBe('UPSTREAM_ERROR');
  });

  it('A19: token TTLs match config', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.redeemMagicLink, () => ({ status: 200, body: FRAPPE_FIXTURES.redeemMagicLink }));
    const testEnv = mergedEnv();
    const code = await makeMagicLink(testEnv, { phone: '919876543221' });
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/redeem', { code }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);

    const phoneParts = body.data.phone_token.split('.');
    const phonePayload = JSON.parse(atob(phoneParts[1].replace(/-/g, '+').replace(/_/g, '/')));
    expect(phonePayload.exp - phonePayload.iat).toBe(90 * 24 * 60 * 60);

    const studentParts = body.data.students[0].token.split('.');
    const studentPayload = JSON.parse(atob(studentParts[1].replace(/-/g, '+').replace(/_/g, '/')));
    expect(studentPayload.exp - studentPayload.iat).toBe(30 * 24 * 60 * 60);
  });
});

describe('POST /auth/select_profile', () => {
  it('B1: happy path', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.selectProfile, () => ({ status: 200, body: FRAPPE_FIXTURES.selectProfile }));
    const testEnv = mergedEnv();
    const phoneToken = await makePhoneToken('919876543299', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', { student_id: 'STU-0002' }, { Authorization: `Bearer ${phoneToken}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.active_student_id).toBe('STU-0002');
    const claims = await verifySessionToken(body.data.token, 'student', testEnv);
    expect(claims).toEqual({ sid: 'STU-0002' });
  });

  it('B2: student token presented instead of phone -> 401 (fails signature check, since it was signed under STUDENT_TOKEN_SECRET but verified against PHONE_TOKEN_SECRET, before the kind check is ever reached)', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const studentToken = await makeStudentToken('STU-0001', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', { student_id: 'STU-0002' }, { Authorization: `Bearer ${studentToken}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/signature does not verify/);
  });

  it('B3: missing student_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const phoneToken = await makePhoneToken('919876543298', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', {}, { Authorization: `Bearer ${phoneToken}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('student_id missing');
  });

  it('B4: Frappe not-found -> 404', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.selectProfile, () => ({
      status: 404,
      body: { message: 'student does not belong to this phone' },
    }));
    const testEnv = mergedEnv();
    const phoneToken = await makePhoneToken('919876543297', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', { student_id: 'STU-9999' }, { Authorization: `Bearer ${phoneToken}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(404);
    const body = await readJson(res);
    expect(body.error.message).toBe('student does not belong to this phone');
  });

  it('B5: expired phone token -> 401', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const expired = await makeExpiredPhoneToken('919876543296', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', { student_id: 'STU-0002' }, { Authorization: `Bearer ${expired}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/expired/);
  });

  it('B6: completed_activities passthrough', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.selectProfile, () => ({
      status: 200,
      body: { ...FRAPPE_FIXTURES.selectProfile, completed_activities: ['video'] },
    }));
    const testEnv = mergedEnv();
    const phoneToken = await makePhoneToken('919876543295', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', { student_id: 'STU-0002' }, { Authorization: `Bearer ${phoneToken}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    const body = await readJson(res);
    expect(body.data.completed_activities).toEqual(['video']);
  });

  it('B8: course-completed student preserves explicit nulls/fields', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.selectProfile, () => ({
      status: 200,
      body: {
        ...FRAPPE_FIXTURES.selectProfile,
        course_completed: true,
        current_learning_unit: null,
        last_completed_unit: 'LU-0120',
      },
    }));
    const testEnv = mergedEnv();
    const phoneToken = await makePhoneToken('919876543294', testEnv);
    const ctx = createExecutionContext();
    const res = await handleRequest(
      await postJson('/auth/select_profile', { student_id: 'STU-0002' }, { Authorization: `Bearer ${phoneToken}` }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.course_completed).toBe(true);
    expect(body.data.current_learning_unit).toBeNull();
    expect(body.data.last_completed_unit).toBe('LU-0120');
  });
});