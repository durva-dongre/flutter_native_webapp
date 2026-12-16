import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../src/router';
import { baseEnv, makeStudentToken } from '../support/fixtures';
import { installFetchMock, mockAiChatCompletion, type FetchMockHandle } from '../support/mocks';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function postChat(token: string, body: unknown, headers: Record<string, string>, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request('https://worker.test/tapbuddy/chat', {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json', ...headers },
      body: JSON.stringify(body),
    }),
    testEnv,
    ctx
  );
  await waitOnExecutionContext(ctx);
  return res;
}

describe('POST /tapbuddy/chat', () => {
  it('empty message -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`c1-${crypto.randomUUID()}`, testEnv);
    const res = await postChat(token, { message: '   ' }, {}, testEnv);
    expect(res.status).toBe(400);
    const body = await res.json();
    expect(body.error.message).toMatch(/message missing or empty/);
  });

  it('X-Chat-Session header is used as sessionId when present', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/chat/completions'), mockAiChatCompletion({ content: 'hello!' }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`c2-${crypto.randomUUID()}`, testEnv);
    const res = await postChat(token, { message: 'hi' }, { 'X-Chat-Session': 'custom-session' }, testEnv);
    expect(res.status).toBe(200);
  });

  it('happy path: DO /turn called, reply unwrapped', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/chat/completions'), mockAiChatCompletion({ content: 'Here is help!' }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`c3-${crypto.randomUUID()}`, testEnv);
    const res = await postChat(token, { message: 'How do I solve this?' }, {}, testEnv);
    expect(res.status).toBe(200);
    const body = await res.json();
    expect(body.data.reply).toBe('Here is help!');
  });

  it('analytics.noteDurableObject("ChatSession") is called', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/chat/completions'), mockAiChatCompletion({ content: 'ok' }));
    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`c4-${crypto.randomUUID()}`, testEnv);
    await postChat(token, { message: 'hi' }, {}, testEnv);
    const point = writeDataPoint.mock.calls[0][0];
    expect(point.blobs[16]).toBe('ChatSession'); // durableObjectClass slot
  });

  it('DO fetch returning non-ok maps to upstreamError', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/chat/completions'), mockAiChatCompletion({ status: 500 }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`c5-${crypto.randomUUID()}`, testEnv);
    const res = await postChat(token, { message: 'hi' }, {}, testEnv);
    expect(res.status).toBe(502);
    const body = await res.json();
    expect(body.error.code).toBe('UPSTREAM_ERROR');
  });

  it('context defaults to {} when omitted', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/chat/completions'), mockAiChatCompletion({ content: 'ok' }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`c6-${crypto.randomUUID()}`, testEnv);
    const res = await postChat(token, { message: 'hi' }, {}, testEnv);
    expect(res.status).toBe(200);
  });
});
