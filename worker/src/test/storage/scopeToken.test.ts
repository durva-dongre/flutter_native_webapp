import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { mintScopeToken, verifyScopeToken } from '../../src/storage/scopeToken';
import type { ProfileScope } from '../../src/storage/profileScope';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

const SECRET = 'test-gallery-scope-secret';

const scope: ProfileScope = { state: 'mh', district: 'pune', school: 'sch-1', grade: 5, assignmentId: 'A1' };

describe('scopeToken', () => {
  it('round trips mint -> verify preserving every field exactly', async () => {
    const token = await mintScopeToken(scope, 86400, SECRET);
    const result = await verifyScopeToken(token, SECRET);
    expect(result).toEqual(scope);
  });

  it('returns null for a tampered payload segment', async () => {
    const token = await mintScopeToken(scope, 86400, SECRET);
    const [payload, sig] = token.split('.');
    const tamperedPayload = payload!.slice(0, -1) + (payload!.slice(-1) === 'A' ? 'B' : 'A');
    expect(await verifyScopeToken(`${tamperedPayload}.${sig}`, SECRET)).toBeNull();
  });

  it('returns null for a tampered signature segment', async () => {
    const token = await mintScopeToken(scope, 86400, SECRET);
    const [payload, sig] = token.split('.');
    const tamperedSig = sig!.slice(0, -1) + (sig!.slice(-1) === 'A' ? 'B' : 'A');
    expect(await verifyScopeToken(`${payload}.${tamperedSig}`, SECRET)).toBeNull();
  });

  it('returns null when expired', async () => {
    const token = await mintScopeToken(scope, 10, SECRET);
    vi.advanceTimersByTime(11_000);
    expect(await verifyScopeToken(token, SECRET)).toBeNull();
  });

  it('returns null when not exactly 2 dot-parts', async () => {
    expect(await verifyScopeToken('a.b.c', SECRET)).toBeNull();
    expect(await verifyScopeToken('onlyonepart', SECRET)).toBeNull();
  });

  it('returns null for non-JSON payload after decode', async () => {
    const badPayload = btoa('not json').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
    expect(await verifyScopeToken(`${badPayload}.sig`, SECRET)).toBeNull();
  });

  it('returns null, never throws, for garbage/binary input', async () => {
    await expect(verifyScopeToken('\x00\x01\x02.garbage', SECRET)).resolves.toBeNull();
  });

  it('returns null for null/undefined input', async () => {
    expect(await verifyScopeToken(null, SECRET)).toBeNull();
    expect(await verifyScopeToken(undefined, SECRET)).toBeNull();
  });
});
