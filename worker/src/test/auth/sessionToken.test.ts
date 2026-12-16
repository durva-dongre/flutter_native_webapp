import { describe, it, expect, vi } from 'vitest';
import { mintStudentToken, mintPhoneToken, verifySessionToken } from '../../src/auth/sessionToken';
import * as hmacModule from '../../src/auth/hmac';
import { baseEnv, makeExpiredStudentToken, makeExpiredPhoneToken } from '../support/fixtures';
import { base64urlEncode } from '../../src/auth/hmac';

const testEnv = baseEnv();

describe('round trips', () => {
  it('mints and verifies a student token', async () => {
    const token = await mintStudentToken('STU-0001', testEnv, 86400);
    const claims = await verifySessionToken(token, 'student', testEnv);
    expect(claims).toEqual({ sid: 'STU-0001' });
  });

  it('mints and verifies a phone token', async () => {
    const token = await mintPhoneToken('919876543210', testEnv, 7776000);
    const claims = await verifySessionToken(token, 'phone', testEnv);
    expect(claims).toEqual({ phone: '919876543210' });
  });
});

describe('rejections', () => {
  it('rejects a student token presented as phone (wrong kind)', async () => {
    const token = await mintStudentToken('STU-0001', testEnv, 86400);
    await expect(verifySessionToken(token, 'phone', testEnv)).rejects.toThrow(/signature does not verify|kind does not match/);
  });

  it('rejects an expired token', async () => {
    const token = await makeExpiredStudentToken('STU-0001', testEnv);
    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow(/expired/);
  });

  it('rejects a token with fewer than 3 parts', async () => {
    await expect(verifySessionToken('onlyonepart', 'student', testEnv)).rejects.toThrow(/not in the expected format/);
  });

  it('rejects a token with more than 3 parts', async () => {
    await expect(verifySessionToken('a.b.c.d', 'student', testEnv)).rejects.toThrow(/not in the expected format/);
  });

  it('rejects a non-base64url signature segment', async () => {
    const token = await mintStudentToken('STU-0001', testEnv, 86400);
    const parts = token.split('.');
    const bad = `${parts[0]}.${parts[1]}.!!!not-base64!!!`;
    await expect(verifySessionToken(bad, 'student', testEnv)).rejects.toThrow(/could not be decoded|does not verify/);
  });

  it('rejects a payload that is not valid JSON after decoding', async () => {
    const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
    const encoder = new TextEncoder();
    const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
    const payloadB64 = base64urlEncode(encoder.encode('not json{'));
    const signingInput = `${headerB64}.${payloadB64}`;
    const sig = await hmacModule.hmacSign(testEnv.STUDENT_TOKEN_SECRET, encoder.encode(signingInput));
    const token = `${signingInput}.${base64urlEncode(sig)}`;
    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow(/payload could not be decoded/);
  });

  it('fails signature check when signed under the wrong secret', async () => {
    const token = await mintPhoneToken('919876543210', testEnv, 86400);
    // present a phone-signed token while claiming student kind + expecting student secret
    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow();
  });

  it('rejects when claims.sid is missing for a student token', async () => {
    const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
    const encoder = new TextEncoder();
    const iat = Math.floor(Date.now() / 1000);
    const exp = iat + 1000;
    const claims = { typ: 'student', iat, exp }; // no sid
    const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
    const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
    const signingInput = `${headerB64}.${payloadB64}`;
    const sig = await hmacModule.hmacSign(testEnv.STUDENT_TOKEN_SECRET, encoder.encode(signingInput));
    const token = `${signingInput}.${base64urlEncode(sig)}`;
    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow(/missing sid claim/);
  });

  it('rejects when claims.phone is missing for a phone token', async () => {
    const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
    const encoder = new TextEncoder();
    const iat = Math.floor(Date.now() / 1000);
    const exp = iat + 1000;
    const claims = { typ: 'phone', iat, exp }; // no phone
    const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
    const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
    const signingInput = `${headerB64}.${payloadB64}`;
    const sig = await hmacModule.hmacSign(testEnv.PHONE_TOKEN_SECRET, encoder.encode(signingInput));
    const token = `${signingInput}.${base64urlEncode(sig)}`;
    await expect(verifySessionToken(token, 'phone', testEnv)).rejects.toThrow(/missing phone claim/);
  });

  it('rejects when claims.typ does not match the requested kind', async () => {
    const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
    const encoder = new TextEncoder();
    const iat = Math.floor(Date.now() / 1000);
    const exp = iat + 1000;
    const claims = { typ: 'bogus', sid: 'STU-1', iat, exp };
    const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
    const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
    const signingInput = `${headerB64}.${payloadB64}`;
    const sig = await hmacModule.hmacSign(testEnv.STUDENT_TOKEN_SECRET, encoder.encode(signingInput));
    const token = `${signingInput}.${base64urlEncode(sig)}`;
    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow(/kind does not match this route/);
  });
});

describe('alg-confusion defense', () => {
  it('rejects a header of {"alg":"none",...} before ever checking the signature', async () => {
    const encoder = new TextEncoder();
    const badHeader = '{"alg":"none","typ":"JWT"}';
    const headerB64 = base64urlEncode(encoder.encode(badHeader));
    const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify({ typ: 'student', sid: 'x', iat: 0, exp: 9999999999 })));
    const token = `${headerB64}.${payloadB64}.garbage-signature`;

    const verifySpy = vi.spyOn(hmacModule, 'hmacVerify');
    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow(/header is not recognized/);
    expect(verifySpy).not.toHaveBeenCalled();
    verifySpy.mockRestore();
  });

  it('rejects a header with reordered keys (byte-exact comparison, not parsed)', async () => {
    const encoder = new TextEncoder();
    const reorderedHeader = '{"typ":"JWT","alg":"HS256"}';
    const headerB64 = base64urlEncode(encoder.encode(reorderedHeader));
    const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify({ typ: 'student', sid: 'x', iat: 0, exp: 9999999999 })));
    const token = `${headerB64}.${payloadB64}.garbage-signature`;

    await expect(verifySessionToken(token, 'student', testEnv)).rejects.toThrow(/header is not recognized/);
  });
});
