import { describe, it, expect, vi, afterEach } from 'vitest';
import { requireStudentToken, requirePhoneToken, extractBearer } from '../../auth/middleware';
import * as sessionTokenModule from '../../auth/sessionToken';
import { baseEnv, makeStudentToken, makePhoneToken } from '../support/fixtures';

const testEnv = baseEnv();

afterEach(() => {
  vi.restoreAllMocks();
});

function reqWithAuth(headerValue: string | null): Request {
  const headers = new Headers();
  if (headerValue !== null) headers.set('Authorization', headerValue);
  return new Request('https://worker.test/x', { headers });
}

describe('requireStudentToken', () => {
  it('returns studentId for a valid student token', async () => {
    const token = await makeStudentToken('STU-0001', testEnv);
    const result = await requireStudentToken(reqWithAuth(`Bearer ${token}`), testEnv);
    expect(result).toEqual({ studentId: 'STU-0001' });
  });

  it('rejects a valid phone token presented to this route (fails signature verification, since it was signed under PHONE_TOKEN_SECRET but checked against STUDENT_TOKEN_SECRET, before the kind field is ever inspected)', async () => {
    const token = await makePhoneToken('919876543210', testEnv);
    await expect(requireStudentToken(reqWithAuth(`Bearer ${token}`), testEnv)).rejects.toThrow(
      /token signature does not verify/
    );
  });

  it('REGRESSION: throws (never returns studentId: undefined) if verifySessionToken returns wrong-shaped claims', async () => {
    const spy = vi.spyOn(sessionTokenModule, 'verifySessionToken').mockResolvedValue({ phone: 'x' } as any);
    const token = await makeStudentToken('STU-0001', testEnv);
    await expect(requireStudentToken(reqWithAuth(`Bearer ${token}`), testEnv)).rejects.toThrow(
      /did not carry student claims/
    );
    spy.mockRestore();
  });

  it('propagates "missing bearer token" when no Authorization header is present', async () => {
    await expect(requireStudentToken(reqWithAuth(null), testEnv)).rejects.toThrow(/missing bearer token/);
  });
});

describe('requirePhoneToken', () => {
  it('returns phone for a valid phone token', async () => {
    const token = await makePhoneToken('919876543210', testEnv);
    const result = await requirePhoneToken(reqWithAuth(`Bearer ${token}`), testEnv);
    expect(result).toEqual({ phone: '919876543210' });
  });

  it('rejects a valid student token presented to this route (fails signature verification, since it was signed under STUDENT_TOKEN_SECRET but checked against PHONE_TOKEN_SECRET, before the kind field is ever inspected)', async () => {
    const token = await makeStudentToken('STU-0001', testEnv);
    await expect(requirePhoneToken(reqWithAuth(`Bearer ${token}`), testEnv)).rejects.toThrow(
      /token signature does not verify/
    );
  });

  it('REGRESSION: throws (never returns phone: undefined) if verifySessionToken returns wrong-shaped claims', async () => {
    const spy = vi.spyOn(sessionTokenModule, 'verifySessionToken').mockResolvedValue({ sid: 'x' } as any);
    const token = await makePhoneToken('919876543210', testEnv);
    await expect(requirePhoneToken(reqWithAuth(`Bearer ${token}`), testEnv)).rejects.toThrow(
      /did not carry phone claims/
    );
    spy.mockRestore();
  });
});

describe('extractBearer', () => {
  it('returns null when the header is missing', () => {
    expect(extractBearer(reqWithAuth(null))).toBeNull();
  });

  it('is case-insensitive on the "Bearer" scheme', () => {
    expect(extractBearer(reqWithAuth('bearer abc123'))).toBe('abc123');
  });

  it('trims extra whitespace around the token', () => {
    expect(extractBearer(reqWithAuth('Bearer    abc123   '))).toBe('abc123');
  });

  it('returns null for a non-Bearer scheme', () => {
    expect(extractBearer(reqWithAuth('Basic abc123'))).toBeNull();
  });

  it('returns null for "Bearer" with nothing after it', () => {
    expect(extractBearer(reqWithAuth('Bearer'))).toBeNull();
    expect(extractBearer(reqWithAuth('Bearer '))).toBeNull();
  });
});