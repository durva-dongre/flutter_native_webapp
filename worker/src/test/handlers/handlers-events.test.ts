import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeStudentToken } from '../support/fixtures';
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

async function callAuthed(path: string, token: string, body: unknown, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request(`https://worker.test${path}`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
      body: JSON.stringify(body),
    }),
    testEnv,
    ctx
  );
  await waitOnExecutionContext(ctx);
  return res;
}

describe('POST /events/enroll', () => {
  it('missing event_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`e1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/events/enroll', token, { idempotency_key: 'abcd' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('event_id missing');
  });

  it('missing idempotency_key -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`e2-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/events/enroll', token, { event_id: 'EV1' }, testEnv);
    expect(res.status).toBe(400);
  });

  it('idempotency round trip', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.enrollEvent, () => ({ status: 200, body: { enrolled: true, already_enrolled: false } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`e3-${crypto.randomUUID()}`, testEnv);
    const reqBody = { event_id: 'EV1', idempotency_key: `e3-${crypto.randomUUID()}` };
    await callAuthed('/events/enroll', token, reqBody, testEnv);
    const second = await callAuthed('/events/enroll', token, reqBody, testEnv);
    const body = await readJson(second);
expect(body.data.repeat).toBe(true);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.enrollEvent)).toBe(1);
  });

  it('response shape includes event_id/student_id/enrolled/already_enrolled/repeat', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.enrollEvent, () => ({ status: 200, body: { enrolled: true, already_enrolled: false } }));
    const testEnv = mergedEnv();
    const studentId = `e4-${crypto.randomUUID()}`;
    const token = await makeStudentToken(studentId, testEnv);
    const res = await callAuthed('/events/enroll', token, { event_id: 'EV1', idempotency_key: `e4-${crypto.randomUUID()}` }, testEnv);
    const body = await readJson(res);
    expect(body.data).toEqual({ event_id: 'EV1', student_id: studentId, enrolled: true, already_enrolled: false, repeat: false });
  });
});

describe('POST /events/is_enrolled', () => {
  it('missing event_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`e5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/events/is_enrolled', token, {}, testEnv);
    expect(res.status).toBe(400);
  });

  it('forwards enrolled/last_activity_type/current_event_learning_unit verbatim', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.isEnrolled, () => ({
      status: 200,
      body: { enrolled: true, last_activity_type: 'video', current_event_learning_unit: 'LU-0210' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`e6-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/events/is_enrolled', token, { event_id: 'EV1' }, testEnv);
    const body = await readJson(res);
    expect(body.data).toEqual({ enrolled: true, last_activity_type: 'video', current_event_learning_unit: 'LU-0210' });
  });
});
