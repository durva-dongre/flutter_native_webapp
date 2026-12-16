import { describe, it, expect, vi, afterEach } from 'vitest';
import { signSubmission, type RawSubmission } from '../../src/storage/resign';
import * as gcsModule from '../../src/storage/gcs';
import * as r2Module from '../../src/storage/r2';
import { baseEnv } from '../support/fixtures';
import { DEFAULT_CONFIG } from '../../src/config/defaults';

const testEnv = baseEnv();
const cfg = {
  MEDIA_MODE_OWN: DEFAULT_CONFIG.MEDIA_MODE_OWN,
  PRESIGN_WINDOW_SECONDS: DEFAULT_CONFIG.PRESIGN_WINDOW_SECONDS,
  PRESIGN_EXPIRY_SECONDS: DEFAULT_CONFIG.PRESIGN_EXPIRY_SECONDS,
};

afterEach(() => {
  vi.restoreAllMocks();
});

function baseRaw(overrides?: Partial<RawSubmission>): RawSubmission {
  return {
    submission_id: 'SUB-0503',
    assignment_id_link: 'CAATA3-U01-A01',
    status: 'Completed',
    attempt_number: 1,
    attempts_remaining: 1,
    updated_at: 1731920700,
    ...overrides,
  };
}

describe('isRealUrl (via signSubmission branch selection)', () => {
  it.each([null, undefined, '', '   ', 'null', 'None', 'NULL'])('treats %j as "no url"', async (value) => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead');
    const result = await signSubmission(testEnv, baseRaw({ view_url: value as any }), cfg);
    expect(result.view_url).toBeUndefined();
    expect(signSpy).not.toHaveBeenCalled();
  });

  it('treats a real URL as real', async () => {
    vi.spyOn(gcsModule, 'gcsSignRead').mockResolvedValue('https://signed');
    const result = await signSubmission(
      testEnv,
      baseRaw({ view_url: 'https://storage.googleapis.com/my-bucket/tapapp/x.webp' }),
      cfg
    );
    expect(result.view_url).toBe('https://signed');
  });
});

describe('parseGcsUrl (via signSubmission branch selection)', () => {
  it('signs against the parsed bucket+key for a plain GCS url', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead').mockResolvedValue('https://signed');
    await signSubmission(testEnv, baseRaw({ view_url: 'https://storage.googleapis.com/my-bucket/tapapp/A/S/sub-1.webp' }), cfg);
    expect(signSpy).toHaveBeenCalledWith(testEnv, 'my-bucket', 'tapapp/A/S/sub-1.webp', cfg.PRESIGN_EXPIRY_SECONDS);
  });

  it('decodes a url-encoded key', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead').mockResolvedValue('https://signed');
    await signSubmission(
      testEnv,
      baseRaw({ view_url: 'https://storage.googleapis.com/my-bucket/path%20with%20space/x.webp' }),
      cfg
    );
    expect(signSpy).toHaveBeenCalledWith(testEnv, 'my-bucket', 'path with space/x.webp', cfg.PRESIGN_EXPIRY_SECONDS);
  });

  it('strips a trailing query string', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead').mockResolvedValue('https://signed');
    await signSubmission(
      testEnv,
      baseRaw({ view_url: 'https://storage.googleapis.com/my-bucket/tapapp/x.webp?X-Goog-Signature=abc' }),
      cfg
    );
    expect(signSpy).toHaveBeenCalledWith(testEnv, 'my-bucket', 'tapapp/x.webp', cfg.PRESIGN_EXPIRY_SECONDS);
  });

  it('passes through unchanged for http (not https)', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead');
    const result = await signSubmission(testEnv, baseRaw({ view_url: 'http://storage.googleapis.com/bucket/key' }), cfg);
    expect(result.view_url).toBe('http://storage.googleapis.com/bucket/key');
    expect(signSpy).not.toHaveBeenCalled();
  });

  it('passes through unchanged when there is no key after the bucket', async () => {
    const result = await signSubmission(testEnv, baseRaw({ view_url: 'https://storage.googleapis.com/' }), cfg);
    expect(result.view_url).toBe('https://storage.googleapis.com/');
  });

  it('passes through unchanged for a non-GCS CDN url', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead');
    const result = await signSubmission(testEnv, baseRaw({ view_url: 'https://other-cdn.example.com/x.webp' }), cfg);
    expect(result.view_url).toBe('https://other-cdn.example.com/x.webp');
    expect(signSpy).not.toHaveBeenCalled();
  });
});

describe('signSubmission branch coverage', () => {
  it('no media at all: zero signing calls, non-media fields forwarded', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead');
    const buildSpy = vi.spyOn(r2Module, 'buildMediaUrl');
    const result = await signSubmission(testEnv, baseRaw({ status: 'Completed' }), cfg);
    expect(signSpy).not.toHaveBeenCalled();
    expect(buildSpy).not.toHaveBeenCalled();
    expect(result.view_url).toBeUndefined();
    expect(result.overall_feedback_audio_url).toBeUndefined();
    expect(result.status).toBe('Completed');
  });

  it('v9 regression: forwards context with no media present', async () => {
    const result = await signSubmission(testEnv, baseRaw({ context: 'event' }), cfg);
    expect(result.context).toBe('event');
  });

  it('object_key + media_location:"gcs" signs against GCS_AUTHENTICATED_BUCKET', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead').mockResolvedValue('https://signed');
    await signSubmission(testEnv, baseRaw({ object_key: 'tapapp/A/S/x.webp', media_location: 'gcs' }), cfg);
    expect(signSpy).toHaveBeenCalledWith(testEnv, testEnv.GCS_AUTHENTICATED_BUCKET, 'tapapp/A/S/x.webp', cfg.PRESIGN_EXPIRY_SECONDS);
  });

  it('object_key + media_location:"r2" calls buildMediaUrl, not gcsSignRead', async () => {
    const signSpy = vi.spyOn(gcsModule, 'gcsSignRead');
    const buildSpy = vi.spyOn(r2Module, 'buildMediaUrl').mockResolvedValue('https://r2-url');
    const result = await signSubmission(testEnv, baseRaw({ object_key: 'tapapp/A/S/x.webp', media_location: 'r2' }), cfg);
    expect(buildSpy).toHaveBeenCalled();
    expect(signSpy).not.toHaveBeenCalled();
    expect(result.view_url).toBe('https://r2-url');
  });

  it('pairing-bug regression: feedback_audio_key without feedback_audio_location does not resolve audio', async () => {
    const result = await signSubmission(testEnv, baseRaw({ feedback_audio_key: 'tapapp/.../audio.mp3' }), cfg);
    expect(result.overall_feedback_audio_url).toBeUndefined();
  });

  it('a GCS url that fails to sign resolves to undefined, not the raw url, and logs the error', async () => {
    vi.spyOn(gcsModule, 'gcsSignRead').mockRejectedValue(new Error('sign failed'));
    const errorSpy = vi.spyOn(console, 'error').mockImplementation(() => {});
    const result = await signSubmission(testEnv, baseRaw({ view_url: 'https://storage.googleapis.com/b/k.webp' }), cfg);
    expect(result.view_url).toBeUndefined();
    expect(errorSpy).toHaveBeenCalled();
  });

  it('forwards unit_completed/course_completed/next_learning_unit_id/unit_status exactly, undefined stays absent', async () => {
    const result = await signSubmission(
      testEnv,
      baseRaw({ unit_completed: true, course_completed: false, next_learning_unit_id: null, unit_status: 'Completed' }),
      cfg
    );
    expect(result.unit_completed).toBe(true);
    expect(result.course_completed).toBe(false);
    expect(result.next_learning_unit_id).toBeNull();
    expect(result.unit_status).toBe('Completed');

    const resultAbsent = await signSubmission(testEnv, baseRaw({}), cfg);
    expect(resultAbsent.unit_completed).toBeUndefined();
    expect(resultAbsent.course_completed).toBeUndefined();
  });
});
