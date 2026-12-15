import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { mintUploadToken, verifyUploadToken } from '../../src/storage/uploadToken';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

const SECRET = 'test-magic-link-secret';
const payload = { studentId: 'STU-0001', objectKey: 'tapapp/A/STU-0001/x-1.webp' };

describe('uploadToken', () => {
  it('round trips mint -> verify preserving studentId/objectKey exactly', async () => {
    const token = await mintUploadToken(payload, 1800, SECRET);
    const result = await verifyUploadToken(token, SECRET);
    expect(result).toMatchObject(payload);
  });

  it('returns null for a tampered payload segment', async () => {
    const token = await mintUploadToken(payload, 1800, SECRET);
    const [p, sig] = token.split('.');
    const tampered = p!.slice(0, -1) + (p!.slice(-1) === 'A' ? 'B' : 'A');
    expect(await verifyUploadToken(`${tampered}.${sig}`, SECRET)).toBeNull();
  });

  it('returns null for a tampered signature segment', async () => {
    const token = await mintUploadToken(payload, 1800, SECRET);
    const [p, sig] = token.split('.');
    const tampered = sig!.slice(0, -1) + (sig!.slice(-1) === 'A' ? 'B' : 'A');
    expect(await verifyUploadToken(`${p}.${tampered}`, SECRET)).toBeNull();
  });

  it('returns null when expired', async () => {
    const token = await mintUploadToken(payload, 10, SECRET);
    vi.advanceTimersByTime(11_000);
    expect(await verifyUploadToken(token, SECRET)).toBeNull();
  });

  it('returns null for malformed structure (not 2 dot-parts)', async () => {
    expect(await verifyUploadToken('a.b.c', SECRET)).toBeNull();
  });

  it('returns null for non-JSON payload after decode', async () => {
    const badPayload = btoa('not json').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    expect(await verifyUploadToken(`${badPayload}.sig`, SECRET)).toBeNull();
  });

  it('returns null, never throws, for garbage input', async () => {
    await expect(verifyUploadToken('garbage-not-a-token', SECRET)).resolves.toBeNull();
  });

  it('returns null for null/undefined input', async () => {
    expect(await verifyUploadToken(null, SECRET)).toBeNull();
    expect(await verifyUploadToken(undefined, SECRET)).toBeNull();
  });

  it('returns null when studentId is the wrong type', async () => {
    const JWT_LIKE = { studentId: 123, objectKey: 'x', exp: Math.floor(Date.now() / 1000) + 1000 };
    const encoder = new TextEncoder();
    const payloadB64 = btoa(String.fromCharCode(...encoder.encode(JSON.stringify(JWT_LIKE))))
      .replace(/\+/g, '-')
      .replace(/\//g, '_')
      .replace(/=+$/, '');
    const key = await crypto.subtle.importKey('raw', encoder.encode(SECRET), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
    const sigBuf = await crypto.subtle.sign('HMAC', key, encoder.encode(payloadB64));
    const sigB64 = btoa(String.fromCharCode(...new Uint8Array(sigBuf)))
      .replace(/\+/g, '-')
      .replace(/\//g, '_')
      .replace(/=+$/, '');
    expect(await verifyUploadToken(`${payloadB64}.${sigB64}`, SECRET)).toBeNull();
  });

  it('returns null when objectKey is missing', async () => {
    const token = await mintUploadToken({ studentId: 'STU-1', objectKey: undefined as any }, 1800, SECRET);
    expect(await verifyUploadToken(token, SECRET)).toBeNull();
  });
});
