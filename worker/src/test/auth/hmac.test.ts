import { describe, it, expect } from 'vitest';
import {
  hmacSign,
  hmacVerify,
  base64urlEncode,
  base64urlDecode,
  base32Encode,
  base32Decode,
  dashGroup,
  stripDashes,
} from '../../src/auth/hmac';

describe('hmacSign / hmacVerify', () => {
  it('round-trips with the correct secret', async () => {
    const data = new TextEncoder().encode('hello');
    const sig = await hmacSign('s1', data);
    expect(await hmacVerify('s1', data, sig)).toBe(true);
  });

  it('fails verification with the wrong secret', async () => {
    const data = new TextEncoder().encode('hello');
    const sig = await hmacSign('s1', data);
    expect(await hmacVerify('s2', data, sig)).toBe(false);
  });

  it('fails verification when the data is tampered', async () => {
    const data = new TextEncoder().encode('hello');
    const sig = await hmacSign('s1', data);
    const tampered = new TextEncoder().encode('hellp');
    expect(await hmacVerify('s1', tampered, sig)).toBe(false);
  });

  it('fails verification when the signature is tampered', async () => {
    const data = new TextEncoder().encode('hello');
    const sig = await hmacSign('s1', data);
    const tamperedSig = new Uint8Array(sig);
    tamperedSig[tamperedSig.length - 1] = (tamperedSig[tamperedSig.length - 1] as number) ^ 0xff;
    expect(await hmacVerify('s1', data, tamperedSig)).toBe(false);
  });

  it('round-trips on empty data', async () => {
    const data = new Uint8Array(0);
    const sig = await hmacSign('s1', data);
    expect(await hmacVerify('s1', data, sig)).toBe(true);
  });
});

describe('base64urlEncode / base64urlDecode', () => {
  it('round-trips bytes that force +/ in standard base64', () => {
    const bytes = new Uint8Array([0xfb, 0xff, 0xbf]);
    const encoded = base64urlEncode(bytes);
    expect(base64urlDecode(encoded)).toEqual(bytes);
  });

  it('round-trips an empty array', () => {
    expect(base64urlEncode(new Uint8Array(0))).toBe('');
    expect(base64urlDecode('')).toEqual(new Uint8Array(0));
  });

  it('produces output with no padding, plus, or slash characters', () => {
    const bytes = new Uint8Array([1]); // forces std-b64 padding
    const encoded = base64urlEncode(bytes);
    expect(encoded).not.toContain('=');
    expect(encoded).not.toContain('+');
    expect(encoded).not.toContain('/');
  });
});

describe('base32Encode / base32Decode', () => {
  it('round-trips at every bit-alignment length', () => {
    const lengths = [0, 1, 2, 3, 4, 5, 8, 16];
    for (const len of lengths) {
      const bytes = new Uint8Array(len);
      for (let i = 0; i < len; i++) bytes[i] = (i * 37 + 11) % 256;
      expect(base32Decode(base32Encode(bytes))).toEqual(bytes);
    }
  });

  it('tolerates lowercase input', () => {
    const bytes = new Uint8Array([1, 2, 3, 4, 5]);
    const encoded = base32Encode(bytes).toLowerCase();
    expect(base32Decode(encoded)).toEqual(bytes);
  });

  it('tolerates stray separators and whitespace', () => {
    const bytes = new Uint8Array([10, 20, 30, 40]);
    const encoded = base32Encode(bytes);
    const withSeparators = encoded.slice(0, 2) + '-' + encoded.slice(2) + ' ';
    expect(base32Decode(withSeparators)).toEqual(bytes);
  });

  it('ignores invalid characters rather than throwing', () => {
    const bytes = new Uint8Array([1, 2, 3]);
    const encoded = base32Encode(bytes);
    // Insert characters not in the base32 alphabet (0, 1, 8, 9).
    const corrupted = encoded + '0189';
    expect(() => base32Decode(corrupted)).not.toThrow();
  });
});

describe('dashGroup / stripDashes', () => {
  it('round-trips when the length is a multiple of the group size', () => {
    const grouped = dashGroup('AAAABBBBCC', 4);
    expect(dashGroup(stripDashes(grouped))).toBe('AAAA-BBBB-CC');
  });

  it('leaves the last group short when length is not a multiple', () => {
    expect(dashGroup('AAAAABB', 4)).toBe('AAAA-ABB');
  });

  it('supports a custom group size', () => {
    expect(dashGroup('ABCDEFGH', 2)).toBe('AB-CD-EF-GH');
  });

  it('stripDashes is a no-op with no dashes present', () => {
    expect(stripDashes('ABCDEF')).toBe('ABCDEF');
  });
});
