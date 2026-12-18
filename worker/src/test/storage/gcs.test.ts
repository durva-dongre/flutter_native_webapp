import { describe, it, expect, afterEach } from 'vitest';
import { gcsSignUpload, gcsSignRead, confirmUploaded, publicHttpsUrl } from '../../storage/gcs';
import { baseEnv, TEST_RSA_PUBLIC_KEY_PEM } from '../support/fixtures';
import { installFetchMock, mockGcsMetadata, type FetchMockHandle } from '../support/mocks';
import { DEFAULT_CONFIG } from '../../config/defaults';

const testEnv = baseEnv();

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
});

function importTestPublicKey(): Promise<CryptoKey> {
  const cleaned = TEST_RSA_PUBLIC_KEY_PEM.replace(/-----BEGIN PUBLIC KEY-----/g, '')
    .replace(/-----END PUBLIC KEY-----/g, '')
    .replace(/\s+/g, '');
  const der = Uint8Array.from(atob(cleaned), (c) => c.charCodeAt(0));
  return crypto.subtle.importKey('spki', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
}

function withOAuthMock(fm: FetchMockHandle) {
  fm.on(
    (req) => req.url.includes('oauth2.googleapis.com/token'),
    () => Response.json({ access_token: 'test-access-token', expires_in: 3600 })
  );
}

describe('gcsSignUpload', () => {
  it('produces a URL with the expected V4 query params', async () => {
    const result = await gcsSignUpload(testEnv, 'tapapp/A/S/x-1.webp', 'image', 'image/webp', DEFAULT_CONFIG);
    const url = new URL(result.uploadUrl);
    expect(url.hostname).toBe('storage.googleapis.com');
    expect(url.searchParams.get('X-Goog-Algorithm')).toBe('GOOG4-RSA-SHA256');
    expect(url.searchParams.get('X-Goog-Credential')).toContain('test-gcs@test.iam.gserviceaccount.com');
    expect(url.searchParams.get('X-Goog-Expires')).toBe(String(DEFAULT_CONFIG.UPLOAD_URL_EXPIRY_SECONDS));
    expect(url.searchParams.get('X-Goog-SignedHeaders')).toBe('content-type;host;x-goog-content-length-range');
    expect(url.searchParams.get('X-Goog-Signature')).toMatch(/^[0-9a-f]{512}$/); // 2048-bit RSA sig -> 256 bytes -> 512 hex chars
  });

  it('returns correct uploadHeaders', async () => {
    const result = await gcsSignUpload(testEnv, 'tapapp/A/S/x-1.webp', 'image', 'image/png', DEFAULT_CONFIG);
    expect(result.uploadHeaders['content-type']).toBe('image/png');
    expect(result.uploadHeaders['x-goog-content-length-range']).toBe(`1,${DEFAULT_CONFIG.UPLOAD_MAX_BYTES_IMAGE}`);
  });

  it('v7 regression: passes contentType through unchanged rather than re-deriving from submissionType', async () => {
    const result = await gcsSignUpload(testEnv, 'tapapp/A/S/x-1.png', 'image', 'image/png', DEFAULT_CONFIG);
    expect(result.contentType).toBe('image/png');
    expect(result.uploadHeaders['content-type']).toBe('image/png');
  });

  it('produces a cryptographically valid signature, verifiable against the known test public key', async () => {
    const result = await gcsSignUpload(testEnv, 'tapapp/A/S/x-1.webp', 'image', 'image/webp', DEFAULT_CONFIG);
    const url = new URL(result.uploadUrl);
    const signatureHex = url.searchParams.get('X-Goog-Signature') as string;
    const sigBytes = new Uint8Array(signatureHex.match(/.{2}/g)!.map((b) => parseInt(b, 16)));

    url.searchParams.delete('X-Goog-Signature');
    const canonicalQuery = [...url.searchParams.entries()]
      .sort(([a], [b]) => (a < b ? -1 : 1))
      .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
      .join('&');
    const canonicalUri = url.pathname;
    const signedHeaders = url.searchParams.get('X-Goog-SignedHeaders') as string;
    const canonicalHeaders =
      `content-type:${result.uploadHeaders['content-type']}\n` +
      `host:storage.googleapis.com\n` +
      `x-goog-content-length-range:${result.uploadHeaders['x-goog-content-length-range']}\n`;
    const canonicalRequest = ['PUT', canonicalUri, canonicalQuery, canonicalHeaders, signedHeaders, 'UNSIGNED-PAYLOAD'].join('\n');
    const hashedCanonicalRequest = [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(canonicalRequest)))]
      .map((b) => b.toString(16).padStart(2, '0'))
      .join('');
    const amz = url.searchParams.get('X-Goog-Date') as string;
    const credential = url.searchParams.get('X-Goog-Credential') as string;
    const credentialScope = credential.split('/').slice(1).join('/');
    const stringToSign = ['GOOG4-RSA-SHA256', amz, credentialScope, hashedCanonicalRequest].join('\n');

    const publicKey = await importTestPublicKey();
    const verified = await crypto.subtle.verify(
      'RSASSA-PKCS1-v1_5',
      publicKey,
      sigBytes,
      new TextEncoder().encode(stringToSign)
    );
    expect(verified).toBe(true);
  });
});

describe('gcsSignRead', () => {
  it('targets the passed-in bucket, not GCS_AUTHENTICATED_BUCKET', async () => {
    const url = await gcsSignRead(testEnv, 'some-other-bucket', 'tapapp/A/S/x.webp', 3600);
    expect(url).toContain('/some-other-bucket/');
    expect(url).not.toContain('/test-gcs-bucket/');
  });
});

describe('confirmUploaded', () => {
  it('returns exists:false on a 404', async () => {
    fetchMock = installFetchMock();
    withOAuthMock(fetchMock);
    fetchMock.on(
      (req) => req.url.includes('storage/v1/b/'),
      mockGcsMetadata({ exists: false })
    );
    const result = await confirmUploaded(testEnv, 'tapapp/A/S/x.webp');
    expect(result).toEqual({ exists: false, sizeBytes: null, contentType: null, generation: null, md5Hash: null });
  });

  it('throws on a non-404 non-ok response', async () => {
    fetchMock = installFetchMock();
    withOAuthMock(fetchMock);
    fetchMock.on((req) => req.url.includes('storage/v1/b/'), () => new Response('err', { status: 500 }));
    await expect(confirmUploaded(testEnv, 'tapapp/A/S/x.webp')).rejects.toThrow(/GCS metadata lookup failed: 500/);
  });

  it('maps a happy-path response', async () => {
    fetchMock = installFetchMock();
    withOAuthMock(fetchMock);
    fetchMock.on(
      (req) => req.url.includes('storage/v1/b/'),
      mockGcsMetadata({ exists: true, sizeBytes: 12345, contentType: 'image/webp', generation: '167', md5Hash: 'abc' })
    );
    const result = await confirmUploaded(testEnv, 'tapapp/A/S/x.webp');
    expect(result).toEqual({ exists: true, sizeBytes: 12345, contentType: 'image/webp', generation: '167', md5Hash: 'abc' });
  });

  it('sizeBytes is null when GCS response omits size', async () => {
    fetchMock = installFetchMock();
    withOAuthMock(fetchMock);
    fetchMock.on(
      (req) => req.url.includes('storage/v1/b/'),
      () => Response.json({ contentType: 'image/webp' })
    );
    const result = await confirmUploaded(testEnv, 'tapapp/A/S/x.webp');
    expect(result.sizeBytes).toBeNull();
  });
});

describe('publicHttpsUrl', () => {
  it('percent-encodes each path segment independently', () => {
    const url = publicHttpsUrl('my-bucket', 'a b/c+d');
    expect(url).toBe('https://storage.googleapis.com/my-bucket/a%20b/c%2Bd');
  });
});