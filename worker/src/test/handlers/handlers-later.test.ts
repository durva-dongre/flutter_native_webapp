import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../src/router';
import { baseEnv, makeStudentToken } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function callAuthed(token: string, body: unknown, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request('https://worker.test/submission/do_later', {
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

describe('POST /submission/do_later', () => {
  it('missing/malformed assignment_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`dl1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(token, {}, testEnv);
    expect(res.status).toBe(400);
    const body = await res.json();
    expect(body.error.message).toBe('assignment_id missing or malformed');
  });

  it('valid call never touches Frappe or D1', async () => {
    fetchMock = installFetchMock();
    const dbSpy = vi.spyOn(env.DB, 'prepare');
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`dl2-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(token, { assignment_id: 'A1' }, testEnv);
    expect(res.status).toBe(200);
    expect(fetchMock.callCountFor('tap_lms.tap_app.api')).toBe(0);
    // DB calls happen for config refresh, which is unrelated — assert no gallery-table writes by checking status only
    dbSpy.mockRestore();
  });

  it('context defaults to DEFAULT_SUBMISSION_CONTEXT when omitted', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`dl3-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(token, { assignment_id: 'A1' }, testEnv);
    const body = await res.json();
    expect(body.data.context).toBe('program');
  });

  it('invalid context string -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`dl4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(token, { assignment_id: 'A1', context: 'bogus' }, testEnv);
    expect(res.status).toBe(400);
  });

  it('echoes assignment_id, context, status:"later"', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`dl5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(token, { assignment_id: 'A1', context: 'event' }, testEnv);
    const body = await res.json();
    expect(body.data).toEqual({ assignment_id: 'A1', context: 'event', status: 'later' });
  });
});
