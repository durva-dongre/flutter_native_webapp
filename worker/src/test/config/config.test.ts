import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { env } from 'cloudflare:test';
import { config, assertConfigValid } from '../../src/config/index';
import { DEFAULT_CONFIG } from '../../src/config/defaults';
import type { ConfigSchema } from '../../src/config/defaults';

describe('config() precedence', () => {
  it('returns DEFAULT_CONFIG values when D1 is empty and no varsOverride given', () => {
    const cfg = config(env, {});
    expect(cfg.GALLERY_PAGE_DEFAULT).toBe(DEFAULT_CONFIG.GALLERY_PAGE_DEFAULT);
    expect(cfg.ID_RANDOM_CHARS).toBe(DEFAULT_CONFIG.ID_RANDOM_CHARS);
  });

  it('varsOverride beats default', () => {
    const cfg = config(env, { GALLERY_PAGE_DEFAULT: '30' });
    expect(cfg.GALLERY_PAGE_DEFAULT).toBe(30);
  });

  it('D1 override beats varsOverride', async () => {
    await env.DB.prepare(`INSERT INTO app_config (key, value) VALUES ('GALLERY_PAGE_DEFAULT', '40')`).run();
    // Force a refresh by calling with a waitUntil-capable ctx substitute awaited manually.
    const fakeCtx = { waitUntil: (p: Promise<unknown>) => p } as unknown as ExecutionContext;
    config(env, { GALLERY_PAGE_DEFAULT: '30' }, fakeCtx);
    // allow the async refresh (awaited via waitUntil above) to settle
    await new Promise((r) => setTimeout(r, 50));
    const cfg = config(env, { GALLERY_PAGE_DEFAULT: '30' });
    expect(cfg.GALLERY_PAGE_DEFAULT).toBe(40);
  });

  it('ignores an unknown varsOverride key without throwing', () => {
    const cfg = config(env, { NOT_A_REAL_KEY: 'x' } as any);
    expect((cfg as any).NOT_A_REAL_KEY).toBeUndefined();
  });

  it('ignores a D1 row whose key is not in RUNTIME_OVERRIDABLE_KEYS', async () => {
    await env.DB.prepare(`INSERT INTO app_config (key, value) VALUES ('MAGIC_TTL_SECONDS_HOME', '999')`).run();
    const fakeCtx = { waitUntil: (p: Promise<unknown>) => p } as unknown as ExecutionContext;
    config(env, {}, fakeCtx);
    await new Promise((r) => setTimeout(r, 50));
    const cfg = config(env, {});
    expect(cfg.MAGIC_TTL_SECONDS_HOME).toBe(DEFAULT_CONFIG.MAGIC_TTL_SECONDS_HOME);
  });
});

describe('coerce() via varsOverride', () => {
  it('coerces a valid numeric string', () => {
    expect(config(env, { GALLERY_PAGE_DEFAULT: '42' }).GALLERY_PAGE_DEFAULT).toBe(42);
  });

  it('falls back to default on a non-numeric string', () => {
    expect(config(env, { GALLERY_PAGE_DEFAULT: 'not-a-number' }).GALLERY_PAGE_DEFAULT).toBe(
      DEFAULT_CONFIG.GALLERY_PAGE_DEFAULT
    );
  });

  it('empty string coerces to 0 for a numeric field (not treated as absent)', () => {
    expect(config(env, { GALLERY_PAGE_DEFAULT: '' }).GALLERY_PAGE_DEFAULT).toBe(0);
  });

  it('coerces boolean "true"/"1" to true, anything else to false', () => {
    expect(config(env, { GALLERY_FALLBACK_ENABLED: 'true' }).GALLERY_FALLBACK_ENABLED).toBe(true);
    expect(config(env, { GALLERY_FALLBACK_ENABLED: '1' }).GALLERY_FALLBACK_ENABLED).toBe(true);
    expect(config(env, { GALLERY_FALLBACK_ENABLED: 'false' }).GALLERY_FALLBACK_ENABLED).toBe(false);
    expect(config(env, { GALLERY_FALLBACK_ENABLED: 'yes' }).GALLERY_FALLBACK_ENABLED).toBe(false);
  });

  it('coerces a valid JSON array string', () => {
    const cascade = [{ field: 'school', gradeMode: 'exact' }];
    const cfg = config(env, { GALLERY_FALLBACK_CASCADE: JSON.stringify(cascade) });
    expect(cfg.GALLERY_FALLBACK_CASCADE).toEqual(cascade);
  });

  it('falls back to default when JSON parses to a non-array', () => {
    const cfg = config(env, { GALLERY_FALLBACK_CASCADE: JSON.stringify({ not: 'an array' }) });
    expect(cfg.GALLERY_FALLBACK_CASCADE).toEqual(DEFAULT_CONFIG.GALLERY_FALLBACK_CASCADE);
  });

  it('falls back to default and logs on invalid JSON', () => {
    const spy = vi.spyOn(console, 'error').mockImplementation(() => {});
    const cfg = config(env, { GALLERY_FALLBACK_CASCADE: 'not json[' });
    expect(cfg.GALLERY_FALLBACK_CASCADE).toEqual(DEFAULT_CONFIG.GALLERY_FALLBACK_CASCADE);
    expect(spy).toHaveBeenCalled();
    spy.mockRestore();
  });
});

describe('D1 refresh timing', () => {
  it('background refresh does not block config() from returning', async () => {
    const hangingDb = {
      prepare: () => ({
        all: () => new Promise(() => {}), // never resolves
      }),
    } as unknown as D1Database;
    const fakeCtx = { waitUntil: (p: Promise<unknown>) => p } as unknown as ExecutionContext;

    const result = await Promise.race([
      Promise.resolve(config({ DB: hangingDb }, {}, fakeCtx)),
      new Promise((resolve) => setTimeout(() => resolve('timeout'), 200)),
    ]);
    expect(result).not.toBe('timeout');
  });
});

describe('assertConfigValid', () => {
  const cases: Array<[string, Partial<ConfigSchema>, RegExp]> = [
    ['default > max', { GALLERY_PAGE_DEFAULT: 100, GALLERY_PAGE_MAX: 50 }, /GALLERY_PAGE_DEFAULT must be <= GALLERY_PAGE_MAX/],
    ['id random chars too short', { ID_RANDOM_CHARS: 5 }, /ID_RANDOM_CHARS too short/],
    ['bad submission context', { DEFAULT_SUBMISSION_CONTEXT: 'bogus' as any }, /DEFAULT_SUBMISSION_CONTEXT must be/],
    ['bad gallery sort', { GALLERY_SORT: 'bogus' as any }, /GALLERY_SORT must be/],
    [
      'row cache exceeds presign expiry',
      { GALLERY_ROW_CACHE_SECONDS: 999999999, PRESIGN_EXPIRY_SECONDS: 1 },
      /GALLERY_ROW_CACHE_SECONDS must be <= PRESIGN_EXPIRY_SECONDS/,
    ],
    [
      'page cache exceeds presign expiry',
      { GALLERY_PAGE_CACHE_SECONDS: 999999999, PRESIGN_EXPIRY_SECONDS: 1 },
      /GALLERY_PAGE_CACHE_SECONDS must be <= PRESIGN_EXPIRY_SECONDS/,
    ],
    [
      'level empty cache exceeds page cache',
      { GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 99999, GALLERY_PAGE_CACHE_SECONDS: 1 },
      /GALLERY_LEVEL_EMPTY_CACHE_SECONDS must be <= GALLERY_PAGE_CACHE_SECONDS/,
    ],
    ['empty cascade', { GALLERY_FALLBACK_CASCADE: [] }, /must contain at least one step/],
    [
      'bad cascade field',
      { GALLERY_FALLBACK_CASCADE: [{ field: 'bogus', gradeMode: 'exact' }] as any },
      /GALLERY_FALLBACK_CASCADE entries must each be/,
    ],
    [
      'bad cascade gradeMode',
      { GALLERY_FALLBACK_CASCADE: [{ field: 'school', gradeMode: 'sometimes' }] as any },
      /GALLERY_FALLBACK_CASCADE entries must each be/,
    ],
    ['non-positive student ttl', { STUDENT_TOKEN_TTL_SECONDS: 0 }, /must be positive/],
    ['negative phone ttl', { PHONE_TOKEN_TTL_SECONDS: -1 }, /must be positive/],
  ];

  it.each(cases)('throws for: %s', (_name, patch, msg) => {
    const bad: ConfigSchema = { ...DEFAULT_CONFIG, ...patch };
    expect(() => assertConfigValid(bad)).toThrow(msg);
  });

  it('does not throw for ID_RANDOM_CHARS at the boundary (6)', () => {
    const cfg: ConfigSchema = { ...DEFAULT_CONFIG, ID_RANDOM_CHARS: 6 };
    expect(() => assertConfigValid(cfg)).not.toThrow();
  });

  it('CANARY: pure DEFAULT_CONFIG passes validation', () => {
    expect(() => assertConfigValid(DEFAULT_CONFIG)).not.toThrow();
  });
});
