import { describe, it, expect } from 'vitest';
import { readJson } from '../support/json';
import {
  resolveAcceptedFormat,
  findAcceptedFormatByExt,
  buildObjectKey,
  parseObjectKey,
  assertObjectKeyMatches,
  mintSubmissionId,
} from '../../storage/keys';

describe('resolveAcceptedFormat', () => {
  it.each([
    ['image', undefined, { ext: 'webp', contentType: 'image/webp' }],
    ['image', null, { ext: 'webp', contentType: 'image/webp' }],
    ['image', '', { ext: 'webp', contentType: 'image/webp' }],
    ['image', 'jpg', { ext: 'jpg', contentType: 'image/jpeg' }],
    ['image', 'JPG', { ext: 'jpg', contentType: 'image/jpeg' }],
    ['image', '.png', { ext: 'png', contentType: 'image/png' }],
    ['image', 'heic', { ext: 'heic', contentType: 'image/heic' }],
    ['video', 'mov', { ext: 'mov', contentType: 'video/quicktime' }],
    ['video', '3gp', { ext: '3gp', contentType: 'video/3gpp' }],
    ['video', 'webm', { ext: 'webm', contentType: 'video/webm' }],
  ] as const)('resolveAcceptedFormat(%s, %j)', (type, hint, expected) => {
    expect(resolveAcceptedFormat(type as any, hint)).toEqual(expected);
  });

  it('throws for a format belonging to the wrong submission type', () => {
    expect(() => resolveAcceptedFormat('image', 'mp4')).toThrow(/webp, jpg, jpeg, png, heic/);
  });

  it('F6: throws "format must be a string" for a non-string, non-nullish hint', () => {
    expect(() => resolveAcceptedFormat('image', 123)).toThrow(/format must be a string/);
    expect(() => resolveAcceptedFormat('image', {})).toThrow(/format must be a string/);
  });
});

describe('findAcceptedFormatByExt', () => {
  it('matches a known extension', () => {
    expect(findAcceptedFormatByExt('image', 'webp')).toEqual({ ext: 'webp', contentType: 'image/webp' });
  });

  it('is case-insensitive', () => {
    expect(findAcceptedFormatByExt('image', 'WEBP')).toEqual({ ext: 'webp', contentType: 'image/webp' });
  });

  it('returns null for an unsupported extension', () => {
    expect(findAcceptedFormatByExt('image', 'tiff')).toBeNull();
  });

  it('matches a video extension', () => {
    expect(findAcceptedFormatByExt('video', 'mp4')).toEqual({ ext: 'mp4', contentType: 'video/mp4' });
  });
});

// ─────────────────────────────────────────────────────────────────────────
// buildObjectKey / parseObjectKey round trip
//
// NEW SHAPE (see storage/keys.ts module docblock):
//   submissions/tapapp{submission_id}_{media_type}.{ext}
// assignmentId/studentId/attempt are accepted-but-ignored on KeyFields for
// call-site compatibility; they are NOT embedded in the key and NOT
// recoverable by parseObjectKey (ParsedObjectKey.attempt is always 1,
// ParsedObjectKey.assignmentId/studentId are always undefined).
//
// All submissionId fixtures below use only characters from the real mint
// alphabet (a-z, 2-7) — the digit "1" and the digit "9" are NOT in that
// alphabet (only 2-7), so neither may appear in a valid submissionId fixture.
// ─────────────────────────────────────────────────────────────────────────

describe('buildObjectKey / parseObjectKey round trip', () => {
  it('builds the expected key shape', () => {
    const key = buildObjectKey({
      submissionId: 'k3f5a2b7x2',
      submissionType: 'image',
      ext: 'webp',
    });
    expect(key).toBe('submissions/tapappk3f5a2b7x2_image.webp');
  });

  it('ignores assignmentId/studentId/attempt when present (call-site compatibility only)', () => {
    const key = buildObjectKey({
      submissionId: 'k3f5a2b7x2',
      submissionType: 'image',
      ext: 'webp',
      assignmentId: 'CAATA3-U01-A01',
      studentId: 'STU-0001',
      attempt: 2,
    });
    expect(key).toBe('submissions/tapappk3f5a2b7x2_image.webp');
  });

  it('builds a video key', () => {
    const key = buildObjectKey({ submissionId: 'abcdef2345', submissionType: 'video', ext: 'mp4' });
    expect(key).toBe('submissions/tapappabcdef2345_video.mp4');
  });

  it('parses that key back into submissionId/submissionType/ext, with attempt pinned to 1', () => {
    const key = 'submissions/tapappk3f5a2b7x2_image.webp';
    expect(parseObjectKey(key)).toEqual({
      submissionId: 'k3f5a2b7x2',
      submissionType: 'image',
      ext: 'webp',
      assignmentId: undefined,
      studentId: undefined,
      attempt: 1,
    });
  });

  it('round trips build -> parse for every accepted submission type', () => {
    for (const [submissionType, ext] of [
      ['image', 'webp'],
      ['video', 'mp4'],
    ] as const) {
      const built = buildObjectKey({ submissionId: 'abcdef2345', submissionType, ext });
      expect(parseObjectKey(built)).toEqual({
        submissionId: 'abcdef2345',
        submissionType,
        ext,
        assignmentId: undefined,
        studentId: undefined,
        attempt: 1,
      });
    }
  });
});

describe('parseObjectKey rejections', () => {
  it('rejects the wrong first segment', () => {
    expect(() => parseObjectKey('wrong/tapappk3f5a2b7x2_image.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects the old 4-segment shape outright (migration is one-way)', () => {
    expect(() => parseObjectKey('tapapp/CAATA3-U01-A01/STU-0001/k3f5a2b7x2-2.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects a missing media-type segment', () => {
    expect(() => parseObjectKey('submissions/tapappk3f5a2b7x2.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects an unsupported media type', () => {
    expect(() => parseObjectKey('submissions/tapappk3f5a2b7x2_audio.mp3')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects an uppercase submission id', () => {
    expect(() => parseObjectKey('submissions/tapappUPPERCASE123_image.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects a submission id shorter than 6 chars', () => {
    expect(() => parseObjectKey('submissions/tapappabc_image.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });
});

describe('assertObjectKeyMatches', () => {
  const validFields = {
    submissionId: 'k3f5a2b7x2',
    submissionType: 'image' as const,
    ext: 'webp',
  };

  it('passes silently on a matching candidate', () => {
    const candidate = buildObjectKey(validFields);
    expect(() => assertObjectKeyMatches(candidate, validFields)).not.toThrow();
  });

  it('passes even when the caller also happens to pass assignmentId/studentId/attempt (ignored, not validated)', () => {
    const candidate = buildObjectKey(validFields);
    expect(() =>
      assertObjectKeyMatches(candidate, { ...validFields, assignmentId: 'anything', studentId: 'anything', attempt: 99 } as any)
    ).not.toThrow();
  });

  it('rejects a malformed submission_id before comparing to the candidate', () => {
    expect(() => assertObjectKeyMatches('irrelevant', { ...validFields, submissionId: 'UPPERCASE' })).toThrow(
      /submission_id is malformed/
    );
  });

  it('rejects a candidate built for a different submission type', () => {
    const candidate = buildObjectKey({ ...validFields, submissionType: 'video', ext: 'mp4' });
    expect(() => assertObjectKeyMatches(candidate, validFields)).toThrow(
      /object_key does not match the key request_upload issued/
    );
  });

  it('rejects a candidate that does not match the rebuilt expected key', () => {
    const candidate = buildObjectKey({ ...validFields, submissionId: 'differentid2' });
    expect(() => assertObjectKeyMatches(candidate, validFields)).toThrow(
      /object_key does not match the key request_upload issued/
    );
  });
});

describe('mintSubmissionId', () => {
  it('produces the requested length using only the base32-like alphabet', () => {
    const id = mintSubmissionId(10);
    expect(id).toHaveLength(10);
    expect(id).toMatch(/^[abcdefghijklmnopqrstuvwxyz234567]+$/);
  });

  it('supports a different length', () => {
    expect(mintSubmissionId(16)).toHaveLength(16);
  });

  it('has no collisions across 1000 generations (statistical sanity)', () => {
    const seen = new Set<string>();
    for (let i = 0; i < 1000; i++) seen.add(mintSubmissionId(10));
    expect(seen.size).toBe(1000);
  });
});