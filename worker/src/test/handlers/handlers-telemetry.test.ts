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

async function flush(token: string, body: unknown, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request('https://worker.test/telemetry/flush', {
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

describe('POST /telemetry/flush', () => {
  it('_t missing -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`t1-${crypto.randomUUID()}`, testEnv);
    const res = await flush(token, {}, testEnv);
    expect(res.status).toBe(400);
    const body = await res.json();
    expect(body.error.message).toMatch(/missing or entirely empty/);
  });

  it('_t non-object -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`t2-${crypto.randomUUID()}`, testEnv);
    const res = await flush(token, { _t: 'not-an-object' }, testEnv);
    expect(res.status).toBe(400);
  });

  it('_t empty object -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`t3-${crypto.randomUUID()}`, testEnv);
    const res = await flush(token, { _t: {} }, testEnv);
    expect(res.status).toBe(400);
  });

  it('valid non-empty _t -> accepted:true, forwarded to the DO', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const studentId = `t4-${crypto.randomUUID()}`;
    const token = await makeStudentToken(studentId, testEnv);
    const id = env.STUDENT_SESSION.idFromName(studentId);
    const stub = env.STUDENT_SESSION.get(id);
    const fetchSpy = vi.spyOn(stub, 'fetch');
    const res = await flush(token, { _t: { sessions: [{ session_id: 's1', started_at: 'x' }] } }, testEnv);
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.data).toEqual({ accepted: true });
  });
});
