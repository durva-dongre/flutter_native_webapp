import { describe, it, expect } from 'vitest';
import { newId, isValidIdempotencyKey, slugify } from '../../src/util/ids';

describe('isValidIdempotencyKey', () => {
  it.each([
    ['abc', false],
    ['abcd', true],
    ['x'.repeat(200), true],
    ['x'.repeat(201), false],
    [123, false],
    [null, false],
    [undefined, false],
    [{}, false],
  ])('isValidIdempotencyKey(%j) -> %j', (input, expected) => {
    expect(isValidIdempotencyKey(input)).toBe(expected);
  });
});

describe('slugify', () => {
  it('strips diacritics and collapses punctuation', () => {
    expect(slugify('Café Supreme!')).toBe('cafe-supreme');
  });

  it('collapses and trims multiple dashes', () => {
    expect(slugify('  ---multiple---dashes---  ')).toBe('multiple-dashes');
  });

  it('truncates to 40 chars', () => {
    expect(slugify('a'.repeat(100))).toHaveLength(40);
  });

  it('falls back to "student" for all-symbol input', () => {
    expect(slugify('!!!')).toBe('student');
  });

  it('falls back to "student" for empty input', () => {
    expect(slugify('')).toBe('student');
  });
});

describe('newId', () => {
  it('produces distinct UUID-v4-shaped strings', () => {
    const a = newId();
    const b = newId();
    expect(a).not.toBe(b);
    const uuidV4 = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    expect(a).toMatch(uuidV4);
    expect(b).toMatch(uuidV4);
  });
});
