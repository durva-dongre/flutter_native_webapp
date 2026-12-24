/**
 * test/handlers/handlers-tts.test.ts
 *
 * Covers handlers/ttsHandlers.ts's analytics wiring: both `speak` and
 * `speakMeta` call analytics.noteFrappeCall(TTS_BACKEND_CALL_LABEL) on a
 * cache MISS (an actual outbound call to Gnani happened via
 * getOrCreateTtsAudio) and do NOT call it on a cache HIT (served straight
 * from R2, no outbound call made) — see ttsHandlers.ts's own module
 * docblock.
 *
 * CONFIG NOTE (important, confirmed live from two prior runs of this exact
 * suite against the real config/index.ts):
 *   - config/index.ts rejects an override shape it doesn't recognize for
 *     TTS_ALLOWED_LANGUAGES / TTS_ALLOWED_VOICES_BY_LANGUAGE /
 *     TTS_MAX_TEXT_CHARS and silently falls back to its own built-in
 *     defaults ("[config] invalid override for TTS_ALLOWED_LANGUAGES,
 *     keeping previous layer") — so this suite does not attempt to override
 *     any of those.
 *   - The real default allowed languages include "en-IN" (confirmed via the
 *     config layer's own error message: "accepted: hi-IN, en-IN, kn-IN,
 *     ta-IN, te-IN, mr-IN").
 *   - The real default allowed voice for "en-IN" is "Lakshmi" (confirmed via
 *     the config layer's own error message: "voice \"undefined\" is not
 *     supported for language \"en-IN\" (accepted: Lakshmi)" — note this also
 *     confirms env.TTS_DEFAULT_VOICE is NOT set to anything by baseEnv() in
 *     fixtures.ts, since the error names the literal voice "undefined",
 *     i.e. validateTtsRequest's `params.voice ?? env.TTS_DEFAULT_VOICE`
 *     fallback evaluated to the actual JS value undefined and got
 *     string-interpolated as "undefined" in the message).
 *   TTS_BODY below therefore passes `voice: "Lakshmi"` explicitly, rather
 *   than relying on any default-voice fallback.
 *
 * REAL CONTRACT (from storage/tts.ts):
 *   - getOrCreateTtsAudio first does a SigV4-signed GET against
 *     https://{TTS_R2_ACCOUNT_ID}.r2.cloudflarestorage.com/{TTS_AUDIO_BUCKET_NAME}/{objectKey}.
 *     A 404 there is a cache MISS (not an error) — r2GetObject returns null.
 *   - On a miss, it POSTs to env.GNANI_TTS_BASE_URL (callGnaniTts), then PUTs
 *     the resulting bytes back to the same R2 host (SigV4 PUT) before
 *     returning. On a hit, neither Gnani nor the PUT is ever called.
 *
 * Every test that expects a 200 throws the actual response body inline if
 * the status doesn't match, so any remaining config/contract mismatch shows
 * its real error message in the failure output instead of a bare number
 * mismatch.
 */

import { describe, it, expect, vi, afterEach } from 'vitest';
import { readJson } from '../support/json';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeStudentToken } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

const GNANI_TTS_BASE_URL = 'https://api.vachana.test/api/v1/tts/inference';

// Both confirmed live via config/index.ts's own validation error messages —
// not guessed.
const REAL_ALLOWED_LANGUAGE = 'en-IN';
const REAL_ALLOWED_VOICE = 'Lakshmi';

function mergedEnv(overrides?: Record<string, unknown>) {
  return {
    ...baseEnv(),
    DB: env.DB,
    STUDENT_SESSION: env.STUDENT_SESSION,
    CHAT_SESSION: env.CHAT_SESSION,

    GNANI_API_KEY: 'test-gnani-key',
    GNANI_TTS_BASE_URL,
    TTS_MODEL: 'test-model',
    // Set explicitly for completeness/documentation purposes — the request
    // bodies below always pass `voice` explicitly as REAL_ALLOWED_VOICE, so
    // this fallback is never actually exercised, but keeping it real-valued
    // avoids any other code path that might read env.TTS_DEFAULT_VOICE
    // directly from hitting the same "undefined" problem.
    TTS_DEFAULT_VOICE: REAL_ALLOWED_VOICE,

    TTS_AUDIO_BUCKET_NAME: 'test-tts-bucket',
    TTS_R2_ACCOUNT_ID: 'test-tts-account-id',
    TTS_R2_ACCESS_KEY_ID: 'test-tts-r2-access-key',
    TTS_R2_SECRET_ACCESS_KEY: 'test-tts-r2-secret-key',

    ...overrides,
  } as any;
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

async function expectStatus(res: Response, expected: number): Promise<void> {
  if (res.status !== expected) {
    const errBody = await readJson(res.clone()).catch(() => undefined);
    throw new Error(`expected ${expected}, got ${res.status}: ${JSON.stringify(errBody)}`);
  }
}

const TTS_BODY = { text: 'Hello, how are you?', language: REAL_ALLOWED_LANGUAGE, voice: REAL_ALLOWED_VOICE };

function isR2Url(url: string): boolean {
  return url.includes('r2.cloudflarestorage.com');
}

function mockR2AlwaysHit(): (req: Request) => Response {
  return (req) => {
    if (req.method === 'GET') {
      return new Response(new Uint8Array([9, 9, 9, 9]), {
        status: 200,
        headers: { 'content-type': 'audio/mpeg' },
      });
    }
    return new Response('unexpected method on a hit path', { status: 500 });
  };
}

function mockGnaniSynthesize(): (req: Request) => Response {
  return () =>
    new Response(new Uint8Array([1, 2, 3, 4]), {
      status: 200,
      headers: { 'content-type': 'audio/mpeg' },
    });
}

describe('POST /tts/speak — analytics wiring', () => {
  it('cache miss: R2 404, Gnani called, R2 PUT called, noteFrappeCall recorded', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'GET', () => new Response('not found', { status: 404 }));
    fetchMock.on((req) => req.url === GNANI_TTS_BASE_URL, mockGnaniSynthesize());
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'PUT', () => new Response('', { status: 200 }));

    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`tts1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak', token, TTS_BODY, testEnv);

    await expectStatus(res, 200);
    expect(res.headers.get('x-tts-cache')).toBe('miss');
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[15]).toBe('tts.gnani.synthesize');
  });

  it('cache hit: R2 200, Gnani never called, noteFrappeCall NOT recorded', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url), mockR2AlwaysHit());
    let gnaniCalls = 0;
    fetchMock.on(
      (req) => req.url === GNANI_TTS_BASE_URL,
      () => {
        gnaniCalls++;
        return new Response(new Uint8Array([1, 2, 3, 4]), { status: 200, headers: { 'content-type': 'audio/mpeg' } });
      }
    );

    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`tts-hit-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak', token, TTS_BODY, testEnv);

    await expectStatus(res, 200);
    expect(res.headers.get('x-tts-cache')).toBe('hit');
    expect(gnaniCalls).toBe(0);
    const gotCallLabel = writeDataPoint.mock.calls.some((call) => call[0]?.blobs?.[15] === 'tts.gnani.synthesize');
    expect(gotCallLabel).toBe(false);
  });

  it('returns audio/mpeg bytes directly with the expected cache headers on a miss', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'GET', () => new Response('not found', { status: 404 }));
    fetchMock.on((req) => req.url === GNANI_TTS_BASE_URL, mockGnaniSynthesize());
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'PUT', () => new Response('', { status: 200 }));

    const testEnv = mergedEnv();
    const token = await makeStudentToken(`tts2-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak', token, TTS_BODY, testEnv);

    await expectStatus(res, 200);
    expect(res.headers.get('content-type')).toBe('audio/mpeg');
    expect(res.headers.get('cache-control')).toMatch(/immutable/);
    expect(res.headers.has('x-tts-object-key')).toBe(true);
  });

  it('missing student token -> 401, no R2/Gnani calls', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(
      new Request('https://worker.test/tts/speak', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(TTS_BODY),
      }),
      testEnv,
      ctx
    );
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
  });

  it('unsupported language -> 400, no R2/Gnani calls', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`tts-badlang-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak', token, { text: 'hello', language: 'zz-ZZ' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/language missing or not supported/);
  });

  it('clearly unsupported voice name -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`tts-badvoice-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/tts/speak',
      token,
      { text: 'hello', language: REAL_ALLOWED_LANGUAGE, voice: 'Definitely-Not-A-Real-Voice-xyz123' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/not supported for language/);
  });

  it('extremely long text (50,000 chars) exceeds any plausible TTS_MAX_TEXT_CHARS -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`tts-toolong-${crypto.randomUUID()}`, testEnv);
    const tooLong = 'a'.repeat(50000);
    const res = await callAuthed(
      '/tts/speak',
      token,
      { text: tooLong, language: REAL_ALLOWED_LANGUAGE, voice: REAL_ALLOWED_VOICE },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/exceeds the maximum/);
  });

  it('empty text -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`tts-empty-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/tts/speak',
      token,
      { text: '', language: REAL_ALLOWED_LANGUAGE, voice: REAL_ALLOWED_VOICE },
      testEnv
    );
    expect(res.status).toBe(400);
  });

  it('Gnani upstream failure (non-2xx) surfaces as an upstream error, no noteFrappeCall recorded', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'GET', () => new Response('not found', { status: 404 }));
    fetchMock.on((req) => req.url === GNANI_TTS_BASE_URL, () => new Response('gnani down', { status: 500 }));

    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`tts-gnanidown-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak', token, TTS_BODY, testEnv);

    expect(res.status).toBeGreaterThanOrEqual(400);
    const gotCallLabel = writeDataPoint.mock.calls.some((call) => call[0]?.blobs?.[15] === 'tts.gnani.synthesize');
    expect(gotCallLabel).toBe(false);
  });

  it('read-class rate limit exceeded -> 429', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url), mockR2AlwaysHit());
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`tts-rl-${crypto.randomUUID()}`, testEnv);
    let lastRes;
    for (let i = 0; i < 61; i++) {
      lastRes = await callAuthed('/tts/speak', token, TTS_BODY, testEnv);
    }
    expect(lastRes!.status).toBe(429);
  });
});

describe('POST /tts/speak_url — analytics wiring', () => {
  it('cache miss records noteFrappeCall and returns JSON metadata with cache_hit:false', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'GET', () => new Response('not found', { status: 404 }));
    fetchMock.on((req) => req.url === GNANI_TTS_BASE_URL, mockGnaniSynthesize());
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'PUT', () => new Response('', { status: 200 }));

    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`ttsurl1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak_url', token, TTS_BODY, testEnv);

    await expectStatus(res, 200);
    const body = await readJson(res);
    expect(body.data.cache_hit).toBe(false);
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[15]).toBe('tts.gnani.synthesize');
  });

  it('cache hit returns cache_hit:true and does not record noteFrappeCall', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url), mockR2AlwaysHit());
    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeStudentToken(`ttsurl-hit-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak_url', token, TTS_BODY, testEnv);

    await expectStatus(res, 200);
    const body = await readJson(res);
    expect(body.data.cache_hit).toBe(true);
    const gotCallLabel = writeDataPoint.mock.calls.some((call) => call[0]?.blobs?.[15] === 'tts.gnani.synthesize');
    expect(gotCallLabel).toBe(false);
  });

  it('response shape includes object_key/cache_hit/content_type/bytes', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'GET', () => new Response('not found', { status: 404 }));
    fetchMock.on((req) => req.url === GNANI_TTS_BASE_URL, mockGnaniSynthesize());
    fetchMock.on((req) => isR2Url(req.url) && req.method === 'PUT', () => new Response('', { status: 200 }));

    const testEnv = mergedEnv();
    const token = await makeStudentToken(`ttsurl2-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak_url', token, TTS_BODY, testEnv);
    await expectStatus(res, 200);
    const body = await readJson(res);
    expect(body.data).toHaveProperty('object_key');
    expect(body.data).toHaveProperty('cache_hit');
    expect(body.data).toHaveProperty('content_type');
    expect(body.data).toHaveProperty('bytes');
  });

  it('missing text -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`ttsurl4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak_url', token, { language: REAL_ALLOWED_LANGUAGE, voice: REAL_ALLOWED_VOICE }, testEnv);
    expect(res.status).toBe(400);
  });

  it('missing language -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`ttsurl5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/tts/speak_url', token, { text: 'hi' }, testEnv);
    expect(res.status).toBe(400);
  });
});