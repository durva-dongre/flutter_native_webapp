import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { readJson } from '../support/json';
import {
  parseServiceAccountJson,
  importRsaPrivateKey,
  getGoogleAccessToken,
  getGoogleAccessTokenCached,
} from '../../storage/gcsAuth';
import { TEST_RSA_PRIVATE_KEY_PEM } from '../support/fixtures'; 
import { base64urlDecode } from '../../auth/hmac';
import { installFetchMock, mockGoogleOAuthToken, type FetchMockHandle } from '../support/mocks';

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

describe('parseServiceAccountJson', () => {
  it('throws when client_email is missing', () => {
    expect(() => parseServiceAccountJson(JSON.stringify({ private_key: 'x' }))).toThrow(
      /missing client_email or private_key/
    );
  });

  it('throws when private_key is missing', () => {
    expect(() => parseServiceAccountJson(JSON.stringify({ client_email: 'a@b.com' }))).toThrow(
      /missing client_email or private_key/
    );
  });

  it('returns both fields when valid', () => {
    const sa = parseServiceAccountJson(JSON.stringify({ client_email: 'a@b.com', private_key: 'x' }));
    expect(sa).toEqual({ client_email: 'a@b.com', private_key: 'x' });
  });
});

describe('importRsaPrivateKey', () => {
  it('imports a PEM with \\r\\n line endings', async () => {
    const withCrlf = TEST_RSA_PRIVATE_KEY_PEM.replace(/\n/g, '\r\n');
    await expect(importRsaPrivateKey(withCrlf)).resolves.toBeTruthy();
  });

  it('imports a PEM with \\n only', async () => {
    await expect(importRsaPrivateKey(TEST_RSA_PRIVATE_KEY_PEM)).resolves.toBeTruthy();
  });
});

describe('getGoogleAccessToken', () => {
  it('posts the correct grant_type and assertion, returns access_token', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), mockGoogleOAuthToken({ accessToken: 'tok-123' }));
    const token = await getGoogleAccessToken(
      { client_email: 'a@b.com', private_key: TEST_RSA_PRIVATE_KEY_PEM },
      'https://www.googleapis.com/auth/x'
    );
    expect(token).toBe('tok-123');
  });

  it('throws with status and body text on a non-ok response', async () => {
    fetchMock = installFetchMock();
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), () => new Response('bad creds', { status: 401 }));
    await expect(
      getGoogleAccessToken({ client_email: 'a@b.com', private_key: TEST_RSA_PRIVATE_KEY_PEM }, 'scope')
    ).rejects.toThrow(/401/);
  });

  it('the assertion JWT decodes with the correct iss/scope/aud', async () => {
    let capturedAssertion = '';
    fetchMock = installFetchMock();
    fetchMock.on(
      (req) => req.url.includes('oauth2.googleapis.com/token'),
      async (req) => {
        const body = await req.clone().text();
        capturedAssertion = new URLSearchParams(body).get('assertion') ?? '';
        return Response.json({ access_token: 'tok', expires_in: 3600 });
      }
    );
    await getGoogleAccessToken({ client_email: 'a@b.com', private_key: TEST_RSA_PRIVATE_KEY_PEM }, 'my-scope');
    const payload = JSON.parse(new TextDecoder().decode(base64urlDecode(capturedAssertion.split('.')[1] as string)));
    expect(payload.iss).toBe('a@b.com');
    expect(payload.scope).toBe('my-scope');
    expect(payload.aud).toBe('https://oauth2.googleapis.com/token');
  });
});

describe('getGoogleAccessTokenCached', () => {
  it('reuses a cached token within TTL (one call across two invocations)', async () => {
    fetchMock = installFetchMock();
    let callCount = 0;
    fetchMock.on(
      (req) => req.url.includes('oauth2.googleapis.com/token'),
      () => {
        callCount++;
        return Response.json({ access_token: `tok-${callCount}`, expires_in: 3600 });
      }
    );
    const sa = { client_email: `cached-${crypto.randomUUID()}@b.com`, private_key: TEST_RSA_PRIVATE_KEY_PEM };
    const t1 = await getGoogleAccessTokenCached(sa, 'scope-a');
    const t2 = await getGoogleAccessTokenCached(sa, 'scope-a');
    expect(t1).toBe(t2);
    expect(callCount).toBe(1);
  });

  it('uses independent cache entries for a different scope', async () => {
    fetchMock = installFetchMock();
    let callCount = 0;
    fetchMock.on(
      (req) => req.url.includes('oauth2.googleapis.com/token'),
      () => {
        callCount++;
        return Response.json({ access_token: `tok-${callCount}`, expires_in: 3600 });
      }
    );
    const sa = { client_email: `scopecache-${crypto.randomUUID()}@b.com`, private_key: TEST_RSA_PRIVATE_KEY_PEM };
    await getGoogleAccessTokenCached(sa, 'scope-a');
    await getGoogleAccessTokenCached(sa, 'scope-b');
    expect(callCount).toBe(2);
  });

  it('mints a fresh token once within the safety margin of expiry', async () => {
    fetchMock = installFetchMock();
    let callCount = 0;
    fetchMock.on(
      (req) => req.url.includes('oauth2.googleapis.com/token'),
      () => {
        callCount++;
        return Response.json({ access_token: `tok-${callCount}`, expires_in: 3600 });
      }
    );
    const sa = { client_email: `margin-${crypto.randomUUID()}@b.com`, private_key: TEST_RSA_PRIVATE_KEY_PEM };
    await getGoogleAccessTokenCached(sa, 'scope-a');
    // ttl is (3600 - 120) seconds; advance past that point.
    vi.advanceTimersByTime((3600 - 120 + 5) * 1000);
    await getGoogleAccessTokenCached(sa, 'scope-a');
    expect(callCount).toBe(2);
  });
});
