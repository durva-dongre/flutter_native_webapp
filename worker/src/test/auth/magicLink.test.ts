import { describe, it, expect } from 'vitest';
import { env } from 'cloudflare:test';
import { parseDest, formatDest, createMagicLinkV2, verifyMagicLinkV2 } from '../../auth/magicLink';
import { DEFAULT_CONFIG } from '../../config/defaults';
import { baseEnv, makeMagicLink, makeExpiredMagicLink, makeTamperedMagicLinkCode, base32Encode, dashGroup, stripDashes } from '../support/fixtures';
import { hmacSign } from '../../auth/hmac';

const testEnv = baseEnv();

describe('parseDest', () => {
  it.each([
    [undefined, undefined],
    ['home', undefined],
    ['later', { type: 'later' }],
    ['gallery', { type: 'gallery', id: undefined }],
    ['gallery:CAATA3-U01-A01', { type: 'gallery', id: 'CAATA3-U01-A01' }],
    ['gallery:bad!id', undefined],
    ['feedback:SUB-0503', { type: 'feedback', id: 'SUB-0503' }],
    ['feedback', undefined],
    ['submit:CAATA3-U02-A01', { type: 'submit', id: 'CAATA3-U02-A01' }],
    ['submit', undefined],
    ['congratulate', undefined],
    ['feedback:Spaceship Assignment-62591', { type: 'feedback', id: 'Spaceship Assignment-62591' }],
  ] as const)('parseDest(%j) -> %j', (input, expected) => {
    expect(parseDest(input)).toEqual(expected);
  });

  it('rejects a dest id over 255 chars', () => {
    expect(parseDest(`feedback:${'x'.repeat(256)}`)).toBeUndefined();
  });

  it('accepts a dest id at exactly 255 chars (boundary)', () => {
    const id = 'x'.repeat(255);
    expect(parseDest(`feedback:${id}`)).toEqual({ type: 'feedback', id });
  });
});

describe('formatDest', () => {
  it('omits the trailing colon when id is undefined', () => {
    expect(formatDest({ type: 'gallery', id: undefined })).toBe('gallery');
  });

  it('formats "later" with no id', () => {
    expect(formatDest({ type: 'later' })).toBe('later');
  });

  it('round-trips every non-undefined parseDest result', () => {
    const cases = [
      'later',
      'gallery',
      'gallery:CAATA3-U01-A01',
      'feedback:SUB-0503',
      'submit:CAATA3-U02-A01',
    ];
    for (const raw of cases) {
      const parsed = parseDest(raw);
      expect(parsed).toBeDefined();
      expect(parseDest(formatDest(parsed!))).toEqual(parsed);
    }
  });
});

describe('createMagicLinkV2 / verifyMagicLinkV2 round trips', () => {
  it.each([
    ['home', undefined, undefined],
    ['later', undefined, undefined],
    ['feedback', 'SUB-0503', 'SUB-0503'],
    ['submit', 'CAATA3-U02-A01', 'CAATA3-U02-A01'],
    ['gallery', 'CAATA3-U01-A01', 'CAATA3-U01-A01'],
    ['gallery', undefined, undefined],
  ] as const)('round trips destType=%s destId=%s', async (destType, destId, expectedId) => {
    const code = await makeMagicLink(testEnv, { phone: '919876543210', destType, destId });
    const payload = await verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code);
    expect(payload.phone).toBe('919876543210');
    if (destType === 'home') {
      expect(payload.dest).toBeUndefined();
    } else {
      expect(payload.dest).toEqual({ type: destType, id: expectedId });
    }
  });

  it.each([
    ['home', 'MAGIC_TTL_SECONDS_HOME'],
    ['feedback', 'MAGIC_TTL_SECONDS_FEEDBACK'],
    ['gallery', 'MAGIC_TTL_SECONDS_GALLERY'],
    ['submit', 'MAGIC_TTL_SECONDS_SUBMIT'],
    ['later', 'MAGIC_TTL_SECONDS_LATER'],
  ] as const)('TTL for destType=%s matches cfg.%s', async (destType, cfgKey) => {
    const destId = destType === 'home' || destType === 'later' ? undefined : 'SUB-0503';
    const code = await makeMagicLink(testEnv, { phone: '919876543210', destType: destType as any, destId });
    const payload = await verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code);
    const expectedExp = Math.floor(Date.now() / 1000) + (DEFAULT_CONFIG as any)[cfgKey];
    expect(Math.abs(payload.exp - expectedExp)).toBeLessThanOrEqual(2);
  });
});

describe('verifyMagicLinkV2 failure paths', () => {
  it('rejects an expired link', async () => {
    const code = await makeExpiredMagicLink(testEnv, { phone: '919876543210' });
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code)).rejects.toThrow(/expired/);
  });

  it('rejects a tampered signature', async () => {
    const code = await makeMagicLink(testEnv, { phone: '919876543210' });
    const tampered = makeTamperedMagicLinkCode(code);
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, tampered)).rejects.toThrow(/does not verify/);
  });

  it('rejects an empty code', async () => {
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, '')).rejects.toThrow(/code missing/);
  });

  it('rejects a non-string code', async () => {
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, 123 as any)).rejects.toThrow(/code missing/);
  });

  it('rejects a non-base32 code', async () => {
    // '0', '1', '8', '9' and '!' are all outside the base32 alphabet
    // (A-Z, 2-7), so this fails the /^[A-Za-z2-7]+$/ shape check immediately —
    // unlike a same-length, alphabet-valid string (e.g. "not-a-real-code",
    // whose letters are all valid base32 characters), which instead gets past
    // that check and fails later with "too short to be valid".
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, 'NOT-A-REAL-018!9')).rejects.toThrow(/base32 format/);
  });

  it('rejects a too-short code', async () => {
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, 'AAAA')).rejects.toThrow(/too short/);
  });

  it('rejects a declared idLen exceeding actual remaining bytes', async () => {
    // Hand-pack: version=2, destType=1 (feedback), exp, nonce, phone, idLen=50, but only a few bytes follow.
    const VERSION = 2;
    const NONCE_LEN = 8;
    const HEADER_LEN = 1 + 1 + 4 + NONCE_LEN + 6;
    const buf = new Uint8Array(HEADER_LEN + 1 + 5); // only 5 bytes of "id" follow
    const view = new DataView(buf.buffer);
    let offset = 0;
    buf[offset++] = VERSION;
    buf[offset++] = 1;
    view.setUint32(offset, Math.floor(Date.now() / 1000) + 1000, false);
    offset += 4;
    offset += NONCE_LEN; // leave nonce as zeros
    offset += 6; // leave phone as zeros
    buf[HEADER_LEN] = 50; // declared idLen=50, but body is far shorter
    const tagFull = await hmacSign(testEnv.MAGIC_LINK_SECRET, buf);
    const tag = tagFull.slice(0, 12);
    const combined = new Uint8Array(buf.length + tag.length);
    combined.set(buf, 0);
    combined.set(tag, buf.length);
    const code = dashGroup(base32Encode(combined));
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code)).rejects.toThrow(/does not match its declared payload length/);
  });

  it('rejects an unsupported version byte', async () => {
    const VERSION = 3;
    const NONCE_LEN = 8;
    const HEADER_LEN = 1 + 1 + 4 + NONCE_LEN + 6;
    const buf = new Uint8Array(HEADER_LEN + 1);
    buf[0] = VERSION;
    buf[HEADER_LEN] = 0;
    const tagFull = await hmacSign(testEnv.MAGIC_LINK_SECRET, buf);
    const tag = tagFull.slice(0, 12);
    const combined = new Uint8Array(buf.length + tag.length);
    combined.set(buf, 0);
    combined.set(tag, buf.length);
    const code = dashGroup(base32Encode(combined));
    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code)).rejects.toThrow(/unsupported magic link version/);
  });

  it('REGRESSION: rejects (does not silently drop dest) when a valid signature carries a malformed embedded dest id', async () => {
    const VERSION = 2;
    const NONCE_LEN = 8;
    const HEADER_LEN = 1 + 1 + 4 + NONCE_LEN + 6;
    const idBytes = new TextEncoder().encode('bad\x00id'); // null byte fails ID_PATTERN
    const buf = new Uint8Array(HEADER_LEN + 1 + idBytes.length);
    const view = new DataView(buf.buffer);
    let offset = 0;
    buf[offset++] = VERSION;
    buf[offset++] = 1; // feedback
    view.setUint32(offset, Math.floor(Date.now() / 1000) + 1000, false);
    offset += 4;
    offset += NONCE_LEN;
    offset += 6;
    buf[HEADER_LEN] = idBytes.length;
    buf.set(idBytes, HEADER_LEN + 1);
    const tagFull = await hmacSign(testEnv.MAGIC_LINK_SECRET, buf);
    const tag = tagFull.slice(0, 12);
    const combined = new Uint8Array(buf.length + tag.length);
    combined.set(buf, 0);
    combined.set(tag, buf.length);
    const code = dashGroup(base32Encode(combined));

    await expect(verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code)).rejects.toThrow(/malformed/);
  });
});

describe('phone packing (F1, F2)', () => {
  it('round-trips a 10-digit phone', async () => {
    const code = await makeMagicLink(testEnv, { phone: '1234567890' });
    const payload = await verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code);
    expect(payload.phone).toBe('1234567890');
  });

  it('round-trips exactly 12 digits', async () => {
    const code = await makeMagicLink(testEnv, { phone: '919876543210' });
    const payload = await verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code);
    expect(payload.phone).toBe('919876543210');
  });

  it('F1 regression: throws (does not truncate) on 13 digits', async () => {
    await expect(makeMagicLink(testEnv, { phone: '9198765432101' })).rejects.toThrow(/phone must be 1-12 digits/);
  });

  it('throws on empty phone', async () => {
    await expect(makeMagicLink(testEnv, { phone: '' })).rejects.toThrow(/phone must be 1-12 digits/);
  });

  it('round-trips a single digit (left-padded internally, zeros stripped back off)', async () => {
    const code = await makeMagicLink(testEnv, { phone: '5' });
    const payload = await verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code);
    expect(payload.phone).toBe('5');
  });

  it('F2 regression: a genuine leading zero is silently stripped on unpack (pinned current behavior)', async () => {
    // NOTE: this is a documented quirk, not a desired behavior. unpackPhoneDigits
    // strips leading zeros unconditionally, so a real phone number that happens
    // to start with 0 loses that digit. Flagged for product follow-up (see F2).
    const code = await makeMagicLink(testEnv, { phone: '0123456789' });
    const payload = await verifyMagicLinkV2(testEnv.MAGIC_LINK_SECRET, code);
    expect(payload.phone).toBe('123456789');
  });
});

describe('dest.id length limits', () => {
  it('throws when dest id exceeds 255 bytes', async () => {
    await expect(
      makeMagicLink(testEnv, { phone: '919876543210', destType: 'feedback', destId: 'x'.repeat(256) })
    ).rejects.toThrow(/dest id too long/);
  });

  it('succeeds at exactly 255 bytes (boundary)', async () => {
    await expect(
      makeMagicLink(testEnv, { phone: '919876543210', destType: 'feedback', destId: 'x'.repeat(255) })
    ).resolves.toBeTruthy();
  });
});