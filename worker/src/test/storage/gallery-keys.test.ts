import { describe, it, expect } from 'vitest';
import {
  resolveAcceptedFormat,
  findAcceptedFormatByExt,
  buildObjectKey,
  parseObjectKey,
  assertObjectKeyMatches,
  mintSubmissionId,
} from '../../src/storage/keys';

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

describe('buildObjectKey / parseObjectKey round trip', () => {
  it('builds the expected key shape', () => {
    const key = buildObjectKey({
      assignmentId: 'CAATA3-U01-A01',
      studentId: 'STU-0001',
      submissionId: 'k3f9a2b7x1',
      attempt: 2,
      ext: 'webp',
    });
    expect(key).toBe('tapapp/CAATA3-U01-A01/STU-0001/k3f9a2b7x1-2.webp');
  });

  it('parses that key back into the original fields', () => {
    const key = 'tapapp/CAATA3-U01-A01/STU-0001/k3f9a2b7x1-2.webp';
    expect(parseObjectKey(key)).toEqual({
      assignmentId: 'CAATA3-U01-A01',
      studentId: 'STU-0001',
      submissionId: 'k3f9a2b7x1',
      attempt: 2,
      ext: 'webp',
    });
  });
});

describe('parseObjectKey rejections', () => {
  it('rejects the wrong first segment', () => {
    expect(() => parseObjectKey('wrong/CAATA3-U01-A01/STU-0001/k3f9a2b7x1-2.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects too few segments', () => {
    expect(() => parseObjectKey('tapapp/only/three')).toThrow(/object_key does not match the expected shape/);
  });

  it('rejects too many segments', () => {
    expect(() => parseObjectKey('tapapp/A/STU-0001/extra/k3f9a2b7x1-2.webp')).toThrow(
      /object_key does not match the expected shape/
    );
  });

  it('rejects a filename not matching id-attempt.ext', () => {
    expect(() => parseObjectKey('tapapp/CAATA3-U01-A01/STU-0001/BADFILENAME')).toThrow(
      /object_key filename does not match the expected shape/
    );
  });

  it('rejects an uppercase submission id', () => {
    expect(() => parseObjectKey('tapapp/CAATA3-U01-A01/STU-0001/UPPERCASE123-1.webp')).toThrow(
      /object_key filename does not match the expected shape/
    );
  });

  it('rejects attempt 0', () => {
    expect(() => parseObjectKey('tapapp/CAATA3-U01-A01/STU-0001/k3f9a2b7x1-0.webp')).toThrow(
      /object_key filename does not match the expected shape/
    );
  });
});

describe('assertObjectKeyMatches', () => {
  const validFields = {
    assignmentId: 'CAATA3-U01-A01',
    studentId: 'STU-0001',
    submissionId: 'k3f9a2b7x1',
    attempt: 1,
    ext: 'webp',
  };

  it('passes silently on a matching candidate', () => {
    const candidate = buildObjectKey(validFields);
    expect(() => assertObjectKeyMatches(candidate, validFields)).not.toThrow();
  });

  it('rejects a malformed assignment_id before comparing to the candidate', () => {
    expect(() =>
      assertObjectKeyMatches('irrelevant', { ...validFields, assignmentId: 'bad!' })
    ).toThrow(/assignment_id is malformed/);
  });

  it('rejects a malformed student_id', () => {
    expect(() => assertObjectKeyMatches('irrelevant', { ...validFields, studentId: 'ab' })).toThrow(
      /student_id is malformed/
    );
  });

  it('rejects a malformed submission_id', () => {
    expect(() => assertObjectKeyMatches('irrelevant', { ...validFields, submissionId: 'UPPERCASE' })).toThrow(
      /submission_id is malformed/
    );
  });

  it('rejects a malformed attempt', () => {
    expect(() => assertObjectKeyMatches('irrelevant', { ...validFields, attempt: 100 })).toThrow(
      /attempt is malformed/
    );
  });

  it('rejects a candidate that does not match the rebuilt expected key', () => {
    const candidate = buildObjectKey({ ...validFields, attempt: 2 });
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
