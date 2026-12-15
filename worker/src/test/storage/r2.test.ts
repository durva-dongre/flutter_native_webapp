import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { r2SignGetDirect, buildMediaUrl, type R2SignEnv } from '../../src/storage/r2';
import { DEFAULT_CONFIG } from '../../src/config/defaults';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

function r2Env(overrides?: Partial<R2SignEnv>): R2SignEnv {
  return {
    R2_ACCESS_KEY_ID: 'test-access-key',
    R2_SECRET_ACCESS_KEY: 'test-secret-key',
    R2_ACCOUNT_ID: 'test-account',
    R2_SUBMISSIONS_BUCKET_NAME: 'test-bucket',
    ...overrides,
  };
}

describe('r2SignGetDirect', () => {
  it('produces an identical URL within the same presign window', async () => {
    const env = r2Env();
    const cfg = { PRESIGN_WINDOW_SECONDS: DEFAULT_CONFIG.PRESIGN_WINDOW_SECONDS, PRESIGN_EXPIRY_SECONDS: DEFAULT_CONFIG.PRESIGN_EXPIRY_SECONDS };
    const url1 = await r2SignGetDirect('tapapp/a/b/c.webp', env, cfg);
    vi.advanceTimersByTime(5000);
    const url2 = await r2SignGetDirect('tapapp/a/b/c.webp', env, cfg);
    expect(url1).toBe(url2);
  });

  it('produces a different URL in a different window', async () => {
    const env = r2Env();
    const cfg = { PRESIGN_WINDOW_SECONDS: 60, PRESIGN_EXPIRY_SECONDS: DEFAULT_CONFIG.PRESIGN_EXPIRY_SECONDS };
    const url1 = await r2SignGetDirect('tapapp/a/b/c.webp', env, cfg);
    vi.advanceTimersByTime(61_000);
    const url2 = await r2SignGetDirect('tapapp/a/b/c.webp', env, cfg);
    expect(url1).not.toBe(url2);
  });

  it('X-Amz-Expires always equals PRESIGN_EXPIRY_SECONDS', async () => {
    const env = r2Env();
    const cfg = { PRESIGN_WINDOW_SECONDS: 60, PRESIGN_EXPIRY_SECONDS: 12345 };
    const url = new URL(await r2SignGetDirect('tapapp/a/b/c.webp', env, cfg));
    expect(url.searchParams.get('X-Amz-Expires')).toBe('12345');
  });
});

describe('buildMediaUrl', () => {
  it('public mode returns an unsigned direct URL with percent-encoded segments', async () => {
    const env = r2Env();
    const cfg = { PRESIGN_WINDOW_SECONDS: 60, PRESIGN_EXPIRY_SECONDS: 3600 };
    const url = await buildMediaUrl('tapapp/a b/c.webp', 'public', env, cfg);
    expect(url).toBe('https://test-account.r2.cloudflarestorage.com/test-bucket/tapapp/a%20b/c.webp');
  });

  it('presigned mode delegates to r2SignGetDirect', async () => {
    const env = r2Env();
    const cfg = { PRESIGN_WINDOW_SECONDS: 60, PRESIGN_EXPIRY_SECONDS: 3600 };
    const direct = await r2SignGetDirect('tapapp/a/b.webp', env, cfg);
    const viaBuild = await buildMediaUrl('tapapp/a/b.webp', 'presigned', env, cfg);
    expect(viaBuild).toBe(direct);
  });
});

describe('signing-key cache', () => {
  it('continues to produce correct signatures after the internal cache clear threshold is exceeded', async () => {
    const cfg = { PRESIGN_WINDOW_SECONDS: 60, PRESIGN_EXPIRY_SECONDS: 3600 };
    // Exceed the internal cache size>4 clear threshold by varying the secret prefix.
    for (let i = 0; i < 6; i++) {
      const env = r2Env({ R2_SECRET_ACCESS_KEY: `secret-${i}` });
      const url = await r2SignGetDirect('tapapp/a/b.webp', env, cfg);
      expect(url).toContain('X-Amz-Signature=');
    }
    // Re-sign with an earlier combo; should still produce a valid-looking signature.
    const env0 = r2Env({ R2_SECRET_ACCESS_KEY: 'secret-0' });
    const url = await r2SignGetDirect('tapapp/a/b.webp', env0, cfg);
    const sig = new URL(url).searchParams.get('X-Amz-Signature');
    expect(sig).toMatch(/^[0-9a-f]{64}$/);
  });
});
