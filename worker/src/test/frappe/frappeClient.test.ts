import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { fetchFrappe } from '../../src/frappe/client';
import { baseEnv } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
});

const testEnv = baseEnv();

describe('mocks.ts self-check', () => {
  it('throws the exact Unmocked fetch message for an unmocked URL', async () => {
    fetchMock = installFetchMock();
    await expect(fetch('https://nowhere.test/x')).rejects.toThrow(/Unmocked fetch: GET https:\/\/nowhere\.test\/x/);
  });

  it('callCountFor on a never-called method returns 0', () => {
    fetchMock = installFetchMock();
    expect(fetchMock.callCountFor('never.called.method')).toBe(0);
  });

  it('reset() clears handlers and allows re-registration for the same method', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.progress_sync', () => ({ status: 200, body: { a: 1 } }));
    await fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {});
    fetchMock.reset();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.progress_sync', () => ({ status: 200, body: { a: 2 } }));
    const result = await fetchFrappe<{ a: number }>(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {});
    expect(result.a).toBe(2);
    expect(fetchMock.callCountFor('tap_lms.tap_app.api.progress.progress_sync')).toBe(1);
  });
});

describe('happy path', () => {
  it('posts correct Authorization, content-type, body, and URL', async () => {
    fetchMock = installFetchMock();
    let captured: Request | null = null;
    fetchMock.on(
      (req) => req.url.includes('/api/method/some.method'),
      async (req) => {
        captured = req;
        return Response.json({ ok: true });
      }
    );
    await fetchFrappe(testEnv, 'some.method', { x: 1 });
    expect(captured!.headers.get('Authorization')).toBe(`token ${testEnv.FRAPPE_API_KEY}:${testEnv.FRAPPE_API_SECRET}`);
    expect(captured!.headers.get('Content-Type')).toBe('application/json');
    expect(captured!.url).toBe(`${testEnv.FRAPPE_BASE_URL}/api/method/some.method`);
  });

  it('unwraps a {message: T} response shape', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => Response.json({ message: { a: 1 } }));
    const result = await fetchFrappe<{ a: number }>(testEnv, 'x', {});
    expect(result).toEqual({ a: 1 });
  });

  it('passes through a bare T response (no message wrapper)', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => Response.json({ a: 1 }));
    const result = await fetchFrappe<{ a: number }>(testEnv, 'x', {});
    expect(result).toEqual({ a: 1 });
  });
});

describe('error mapping', () => {
  it('404 maps to notFound with message from body', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => Response.json({ message: 'not found here' }, { status: 404 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ code: 'NOT_FOUND', message: 'not found here', httpStatus: 404 });
  });

  it('404 with no body message uses the default message', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => new Response('{}', { status: 404 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ message: 'The requested resource was not found.' });
  });

  it('409 maps to conflict with subCode', async () => {
    fetchMock = installFetchMock();
    fetchMock.on(
      (req) => req.url.includes('/api/method/x'),
      () => Response.json({ message: 'limit reached', error_code: 'weekly_cap' }, { status: 409 })
    );
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ code: 'CONFLICT', subCode: 'weekly_cap' });
  });

  it('403 maps to forbidden and is NOT retried even for a retryable method', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.progress_sync', () => ({
      status: 403,
      body: { message: 'nope' },
    }));
    await expect(fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {})).rejects.toMatchObject({
      code: 'FORBIDDEN',
      httpStatus: 403,
    });
    expect(fetchMock.callCountFor('tap_lms.tap_app.api.progress.progress_sync')).toBe(1);
  });

  it('401 maps to unauthorized, not retried', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.progress_sync', () => ({
      status: 401,
      body: { message: 'bad auth' },
    }));
    await expect(fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {})).rejects.toMatchObject({
      code: 'UNAUTHORIZED',
    });
    expect(fetchMock.callCountFor('tap_lms.tap_app.api.progress.progress_sync')).toBe(1);
  });

  it('400 with error_code student_not_found maps to studentNotFound', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => Response.json({ error_code: 'student_not_found' }, { status: 400 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ code: 'STUDENT_NOT_FOUND' });
  });

  it('400 with other error_code maps to invalidInput with subCode', async () => {
    fetchMock = installFetchMock();
    fetchMock.on(
      (req) => req.url.includes('/api/method/x'),
      () => Response.json({ error_code: 'something_else', message: 'bad field' }, { status: 400 })
    );
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ code: 'INVALID_INPUT', message: 'bad field', subCode: 'something_else' });
  });

  it('400 with no body maps to invalidInput default message', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => new Response('{}', { status: 400 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ message: 'Invalid input.' });
  });

  it('>=500 maps to upstreamError', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => new Response('err', { status: 503 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ code: 'UPSTREAM_ERROR' });
  });

  it('unhandled status falls to serverError with debug info', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => new Response(JSON.stringify({ weird: 'body' }), { status: 418 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({
      code: 'SERVER_ERROR',
    });
    try {
      await fetchFrappe(testEnv, 'x', {});
    } catch (err: any) {
      expect(err.message).toContain('DEBUG: Frappe returned unhandled status 418');
      expect(err.message).toContain('weird');
    }
  });

  it('unparseable JSON body falls through to status-only mapping', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('/api/method/x'), () => new Response('not json{', { status: 404 }));
    await expect(fetchFrappe(testEnv, 'x', {})).rejects.toMatchObject({ code: 'NOT_FOUND' });
  });
});

describe('retry policy', () => {
  it('retryable method: 500 then 200 succeeds on attempt 2', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.progress_sync', (_body, attempt) =>
      attempt === 1 ? { status: 500 } : { status: 200, body: { ok: true } }
    );
    const promise = fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {});
    await vi.advanceTimersByTimeAsync(400);
    const result = await promise;
    expect(result).toEqual({ ok: true });
    expect(fetchMock.callCountFor('tap_lms.tap_app.api.progress.progress_sync')).toBe(2);
  });

  it('retryable method: both attempts 500 throws upstreamError after exactly 2 calls', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.progress_sync', () => ({ status: 500 }));
    const promise = fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {});
    promise.catch(() => {});
    await vi.advanceTimersByTimeAsync(400);
    await expect(promise).rejects.toMatchObject({ code: 'UPSTREAM_ERROR' });
    expect(fetchMock.callCountFor('tap_lms.tap_app.api.progress.progress_sync')).toBe(2);
  });

  it('non-retryable method fails immediately after exactly 1 call', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod('tap_lms.tap_app.api.progress.submit_video_watched', () => ({ status: 500 }));
    await expect(fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.submit_video_watched', {})).rejects.toMatchObject({
      code: 'UPSTREAM_ERROR',
    });
    expect(fetchMock.callCountFor('tap_lms.tap_app.api.progress.submit_video_watched')).toBe(1);
  });

  it('network-level throw on a retryable method is retried once', async () => {
    fetchMock = installFetchMock();
    let attempt = 0;
    fetchMock.on(
      (req) => req.url.includes('progress_sync'),
      () => {
        attempt++;
        if (attempt === 1) throw new DOMException('aborted');
        return Response.json({ ok: true });
      }
    );
    const promise = fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.progress_sync', {});
    await vi.advanceTimersByTimeAsync(400);
    await expect(promise).resolves.toEqual({ ok: true });
  });

  it('network-level throw on a non-retryable method fails after 1 attempt', async () => {
    fetchMock = installFetchMock();
    fetchMock.on(
      (req) => req.url.includes('submit_quiz'),
      () => {
        throw new Error('network boom');
      }
    );
    await expect(fetchFrappe(testEnv, 'tap_lms.tap_app.api.progress.submit_quiz', {})).rejects.toMatchObject({
      code: 'UPSTREAM_ERROR',
    });
  });

  it.each([
    'get_profile',
    'progress_sync',
    'last_submission',
    'check_attempt_cap',
    'list_submissions',
    'get_submission',
    'get_profile_scope',
    'is_enrolled',
  ])('every entry in RETRYABLE_READ_METHODS retries: %s', async (shortName) => {
    fetchMock = installFetchMock();
    const fullMethod = `tap_lms.tap_app.api.x.${shortName}`;
    fetchMock.onFrappeMethod(fullMethod, (_body, attempt) => (attempt === 1 ? { status: 500 } : { status: 200, body: { ok: true } }));
    const promise = fetchFrappe(testEnv, fullMethod, {});
    await vi.advanceTimersByTimeAsync(400);
    await expect(promise).resolves.toEqual({ ok: true });
  });
});

describe('timeout', () => {
  it('aborts when fetch never resolves', async () => {
    fetchMock = installFetchMock();
    fetchMock.on(
      (req) => req.url.includes('/api/method/x'),
      (req) =>
        new Promise<Response>((_resolve, reject) => {
          req.signal?.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')));
        })
    );
    const promise = fetchFrappe(testEnv, 'x', {}, { timeoutMs: 50 });
    promise.catch(() => {});
    await vi.advanceTimersByTimeAsync(100);
    await expect(promise).rejects.toBeTruthy();
  });
});
