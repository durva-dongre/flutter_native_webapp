import { describe, it, expect } from 'vitest';
import { packTaps, packedTapsToBase64, packTapsToBase64, type RawTap } from '../../src/storage/packTaps';

function decodeBase64(b64: string): Uint8Array {
  const binary = atob(b64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

describe('packTaps', () => {
  it('produces 6 bytes per tap', () => {
    const taps: RawTap[] = [{ t: 100, x: 50, y: 60 }];
    expect(packTaps(taps, 200)).toHaveLength(6);
  });

  it('clampU16: negative clamps to 0', () => {
    const packed = packTaps([{ t: 0, x: -5, y: 0 }], 10);
    const view = new DataView(packed.buffer);
    expect(view.getUint16(0, false)).toBe(0);
  });

  it('clampU16: NaN clamps to 0', () => {
    const packed = packTaps([{ t: 0, x: NaN, y: 0 }], 10);
    const view = new DataView(packed.buffer);
    expect(view.getUint16(0, false)).toBe(0);
  });

  it('clampU16: Infinity clamps to 0', () => {
    const packed = packTaps([{ t: 0, x: Infinity, y: 0 }], 10);
    const view = new DataView(packed.buffer);
    expect(view.getUint16(0, false)).toBe(0);
  });

  it('clampU16: over max (65536) clamps to 65535', () => {
    const packed = packTaps([{ t: 0, x: 65536, y: 0 }], 10);
    const view = new DataView(packed.buffer);
    expect(view.getUint16(0, false)).toBe(65535);
  });

  it('clampU16: fractional values round', () => {
    const packed = packTaps([{ t: 0, x: 100.7, y: 0 }], 10);
    const view = new DataView(packed.buffer);
    expect(view.getUint16(0, false)).toBe(101);
  });

  it('caps at maxTaps, preserving original order (first N, not sampled)', () => {
    const taps: RawTap[] = Array.from({ length: 5 }, (_, i) => ({ t: i, x: i, y: i }));
    const packed = packTaps(taps, 2);
    expect(packed).toHaveLength(12); // 2 taps * 6 bytes
    const view = new DataView(packed.buffer);
    expect(view.getUint16(0, false)).toBe(0); // first tap's x
    expect(view.getUint16(6, false)).toBe(1); // second tap's x
  });

  it('returns a zero-length buffer for zero taps, no throw', () => {
    expect(packTaps([], 200)).toHaveLength(0);
  });
});

describe('packedTapsToBase64 / packTapsToBase64', () => {
  it('round-trips through manual base64 decode back to the original packed bytes', () => {
    const taps: RawTap[] = [
      { t: 10, x: 20, y: 30 },
      { t: 40, x: 50, y: 60 },
    ];
    const packed = packTaps(taps, 200);
    const b64 = packedTapsToBase64(packed);
    const decoded = decodeBase64(b64);
    expect(decoded).toEqual(packed);
  });

  it('packTapsToBase64 is consistent with packTaps + packedTapsToBase64', () => {
    const taps: RawTap[] = [{ t: 1, x: 2, y: 3 }];
    expect(packTapsToBase64(taps, 200)).toBe(packedTapsToBase64(packTaps(taps, 200)));
  });
});
