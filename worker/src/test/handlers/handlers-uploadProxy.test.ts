import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeUploadToken } from '../support/fixtures';
import { installFetchMock, mockGcsPut, type FetchMockHandle } from '../support/mocks';
import { buildObjectKey } from '../../storage/keys';
import { readJson } from '../support/json';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function putUpload(token: string, body: BodyInit | null, headers: Record<string, string>, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request(`https://worker.test/submission/upload/${token}`, { method: 'PUT', headers, body }),
    testEnv,
    ctx
  );
  await waitOnExecutionContext(ctx);
  return res;
}

function validObjectKey(): string {
  return buildObjectKey({ submissionId: 'abcdef2345', submissionType: 'image', ext: 'webp' });
}

describe('PUT /submission/upload/:token', () => {
  it('missing/malformed token -> 401, GCS never called', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const res = await putUpload('not-a-real-token', 'bytes', {}, testEnv);
    expect(res.status).toBe(401);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/missing, malformed, or expired/);
  });

  it('expired token -> 401', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const objectKey = validObjectKey();
    const expiredToken = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, -10);
    const res = await putUpload(expiredToken, 'bytes', {}, testEnv);
    expect(res.status).toBe(401);
  });

  it('unsupported extension in the token-bound object_key -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const objectKey = 'submissions/tapappabcdef2345_image.tiff';
    const token = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, 1800);
    const res = await putUpload(token, 'bytes', {}, testEnv);
    expect(res.status).toBe(400);
  });

  it('Content-Length over max fails fast before reading the body', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const objectKey = validObjectKey();
    const token = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, 1800);

    const hugeSize = 999999999;
    const req = new Request(`https://worker.test/submission/upload/${token}`, {
      method: 'PUT',
      headers: { 'content-length': String(hugeSize) },
      body: 'small-body',
    });
    const arrayBufferSpy = vi.spyOn(req, 'arrayBuffer');
    const ctx = createExecutionContext();
    const res = await handleRequest(req, testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.code).toBe('upload_size_invalid');
    expect(arrayBufferSpy).not.toHaveBeenCalled();
  });

  it('empty body -> 400 "upload body is empty"', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const objectKey = validObjectKey();
    const token = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, 1800);
    const res = await putUpload(token, new Uint8Array(0), {}, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/upload body is empty/);
  });

  it('actual body size over max (no Content-Length) -> upload_size_invalid', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const objectKey = validObjectKey();
    const token = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, 1800);
    const bigBytes = new Uint8Array(11 * 1024 * 1024); // over 10MB image max
    const res = await putUpload(token, bigBytes, {}, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.code).toBe('upload_size_invalid');
  });

  it('GCS PUT non-ok -> upload_size_invalid-shaped failure with status embedded, logged', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.method === 'PUT' && req.url.includes('storage.googleapis.com'), mockGcsPut({ status: 500 }));
    const errorSpy = vi.spyOn(console, 'error').mockImplementation(() => {});
    const testEnv = mergedEnv();
    const objectKey = validObjectKey();
    const token = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, 1800);
    const res = await putUpload(token, new Uint8Array(100), {}, testEnv);
    expect(res.status).toBe(400);
    expect(errorSpy).toHaveBeenCalled();
    errorSpy.mockRestore();
  });

  it('happy path: signs a fresh GCS PUT and forwards bytes, returns {ok:true}', async () => {
    fetchMock = installFetchMock();
    let capturedBody: ArrayBuffer | null = null;
    fetchMock.on(
      (req) => req.method === 'PUT' && req.url.includes('storage.googleapis.com'),
      async (req) => {
        capturedBody = await req.clone().arrayBuffer();
        return new Response('', { status: 200 });
      }
    );
    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const objectKey = validObjectKey();
    const token = await makeUploadToken({ studentId: 'STU-1', objectKey }, testEnv, 1800);
    const bytes = new Uint8Array([1, 2, 3, 4]);
    const res = await putUpload(token, bytes, {}, testEnv);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body).toEqual({ ok: true });
    expect(new Uint8Array(capturedBody!)).toEqual(bytes);
  });
});