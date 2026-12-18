import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeStudentToken } from '../support/fixtures';
import { installFetchMock, mockGcsMetadata, mockGoogleOAuthToken, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../frappe/mapRequest';
import { readJson } from '../support/json';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

const OBJECT_KEY_RE = /^submissions\/tapapp([a-z2-7]{6,16})_(image|video)\.([A-Za-z0-9]{1,10})$/;

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function callAuthed(path: string, token: string, body: unknown, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(
    new Request(`https://worker.test${path}`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'content-type': 'application/json' },
      body: JSON.stringify(body),
    }),
    testEnv,
    ctx
  );
  await waitOnExecutionContext(ctx);
  return res;
}

describe('POST /submission/request_upload', () => {
  it('R1: attempt 1, default format', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const studentId = `r1-${crypto.randomUUID()}`;
    const token = await makeStudentToken(studentId, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'image' }, testEnv);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.object_key).toMatch(OBJECT_KEY_RE);
    expect(body.data.object_key).toMatch(/_image\.webp$/);
    expect(body.data.content_type).toBe('image/webp');
    expect(body.data.upload_url.startsWith('https://worker.test/submission/upload/')).toBe(true);
    expect(body.data.upload_headers['x-goog-content-length-range']).toBe('1,10485760');
  });

  it('R2: explicit format jpg', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r2-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/submission/request_upload',
      token,
      { assignment_id: 'CAATA3-U01-A01', submission_type: 'image', format: 'jpg' },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.object_key.endsWith('.jpg')).toBe(true);
    expect(body.data.content_type).toBe('image/jpeg');
  });

  it('R3: video event context', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r3-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/submission/request_upload',
      token,
      { assignment_id: 'CAATA3-U01-A01', submission_type: 'video', context: 'event' },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.object_key.endsWith('.mp4')).toBe(true);
    expect(body.data.object_key).toMatch(/_video\.mp4$/);
    expect(body.data.content_type).toBe('video/mp4');
    expect(body.data.max_size_bytes).toBe(52428800);
    expect(body.data.upload_headers['x-goog-content-length-range']).toBe('1,52428800');
    expect(body.data.context).toBe('event');
  });

  it('R4: attempt 2 (attempt number no longer appears in the key; key shape is attempt-independent)', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 2, attempts_remaining: 0 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'image' }, testEnv);
    const body = await readJson(res);
    expect(body.data.object_key).toMatch(OBJECT_KEY_RE);
    expect(body.data.attempt_number).toBe(2);
    expect(body.data.attempts_remaining).toBe(0);
  });

  it('R5: idempotent double-tap, check_attempt_cap called once', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r5-${crypto.randomUUID()}`, testEnv);
    const reqBody = { assignment_id: 'CAATA3-U01-A01', submission_type: 'image', idempotency_key: `r5-${crypto.randomUUID()}` };
    const first = await callAuthed('/submission/request_upload', token, reqBody, testEnv);
    const second = await callAuthed('/submission/request_upload', token, reqBody, testEnv);
    const firstBody = await readJson(first);
    const secondBody = await readJson(second);
    expect(secondBody.data.object_key).toBe(firstBody.data.object_key);
    expect(secondBody.data.repeat).toBe(true);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.checkAttemptCap)).toBe(1);
  });

  it('R6: idempotency key omitted entirely still succeeds', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r6-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'image' }, testEnv);
    const body = await readJson(res);
    expect(body.data.repeat).toBe(false);
  });

  it('R7: CONFLICT attempt cap reached', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 409, body: { message: 'submission attempt cap already reached' } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r7-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'image' }, testEnv);
    expect(res.status).toBe(409);
  });

  it('R11: bad format -> 400 with accepted-formats message', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r11-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/submission/request_upload',
      token,
      { assignment_id: 'CAATA3-U01-A01', submission_type: 'image', format: 'gif' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/accepted: webp, jpg, jpeg, png, heic/);
  });

  it('R13: course_completed sub_code forwarded', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({
      status: 400,
      body: { message: 'course already completed; no further submissions are accepted', error_code: 'course_completed' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r13-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'image' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.sub_code).toBe('course_completed');
  });

  it('R15: missing assignment_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r15-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { submission_type: 'image' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('assignment_id missing or malformed');
  });

  it('R16: assignment_id with a space succeeds', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r16-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/submission/request_upload',
      token,
      { assignment_id: 'Spaceship Assignment-62591', submission_type: 'image' },
      testEnv
    );
    expect(res.status).toBe(200);
  });

  it('R17: invalid submission_type -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r17-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'audio' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/image, video/);
  });

  it('R18: turn budget (2/120s)', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`r18-${crypto.randomUUID()}`, testEnv);
    await callAuthed('/submission/request_upload', token, { assignment_id: 'A1', submission_type: 'image', idempotency_key: `k1-${crypto.randomUUID()}` }, testEnv);
    await callAuthed('/submission/request_upload', token, { assignment_id: 'A1', submission_type: 'image', idempotency_key: `k2-${crypto.randomUUID()}` }, testEnv);
    const third = await callAuthed('/submission/request_upload', token, { assignment_id: 'A1', submission_type: 'image', idempotency_key: `k3-${crypto.randomUUID()}` }, testEnv);
    expect(third.status).toBe(429);
  });
});

describe('POST /submission/submit_artwork', () => {
  async function requestUploadFor(testEnv: any, token: string): Promise<string> {
    fetchMock.onFrappeMethod(FRAPPE_METHODS.checkAttemptCap, () => ({ status: 200, body: { attempt_number: 1, attempts_remaining: 1 } }));
    const res = await callAuthed('/submission/request_upload', token, { assignment_id: 'CAATA3-U01-A01', submission_type: 'image' }, testEnv);
    if (res.status !== 200) {
      const errBody = await readJson(res.clone());
      throw new Error(`requestUploadFor: expected 200 from /submission/request_upload, got ${res.status}: ${JSON.stringify(errBody)}`);
    }
    const body = await readJson(res);
    const objectKey = body.data.object_key as string;
    if (!OBJECT_KEY_RE.test(objectKey)) {
      throw new Error(`requestUploadFor: object_key "${objectKey}" does not match OBJECT_KEY_RE`);
    }
    return objectKey;
  }

  it('A1: success, submission_id passthrough fix', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a1-${crypto.randomUUID()}`, testEnv);
    const objectKey = await requestUploadFor(testEnv, token);
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), mockGoogleOAuthToken());
    fetchMock.on((req) => req.url.includes('storage/v1/b/'), mockGcsMetadata({ exists: true, sizeBytes: 50000, contentType: 'image/webp' }));
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitArtwork, () => ({
      status: 200,
      body: { submission_id: 'SUB-0503', status: 'Pending', created_at: 'x', assignment_id_link: 'CAATA3-U01-A01', attempt_number: 1, attempts_remaining: 1, points_awarded: 25, points_total: 885, updated_at: 1 },
    }));
    const res = await callAuthed(
      '/submission/submit_artwork',
      token,
      { assignment_id: 'CAATA3-U01-A01', object_key: objectKey, idempotency_key: `a1-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.submission_id).toBe('SUB-0503');
  });

  it('A2: Frappe omits submission_id -> response omits the key', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a2-${crypto.randomUUID()}`, testEnv);
    const objectKey = await requestUploadFor(testEnv, token);
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), mockGoogleOAuthToken());
    fetchMock.on((req) => req.url.includes('storage/v1/b/'), mockGcsMetadata({ exists: true, sizeBytes: 50000, contentType: 'image/webp' }));
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitArtwork, () => ({
      status: 200,
      body: { status: 'Pending', created_at: 'x', assignment_id_link: 'CAATA3-U01-A01', attempt_number: 1, attempts_remaining: 1, updated_at: 1 },
    }));
    const res = await callAuthed(
      '/submission/submit_artwork',
      token,
      { assignment_id: 'CAATA3-U01-A01', object_key: objectKey, idempotency_key: `a2-${crypto.randomUUID()}` },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data).not.toHaveProperty('submission_id');
  });

  it('A5: GCS object not found -> 400 upload_not_confirmed', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a5-${crypto.randomUUID()}`, testEnv);
    const objectKey = await requestUploadFor(testEnv, token);
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), mockGoogleOAuthToken());
    fetchMock.on((req) => req.url.includes('storage/v1/b/'), mockGcsMetadata({ exists: false }));
    const res = await callAuthed(
      '/submission/submit_artwork',
      token,
      { assignment_id: 'CAATA3-U01-A01', object_key: objectKey, idempotency_key: `a5-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.code).toBe('upload_not_confirmed');
  });

  it('A6: size too large -> upload_size_invalid', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a6-${crypto.randomUUID()}`, testEnv);
    const objectKey = await requestUploadFor(testEnv, token);
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), mockGoogleOAuthToken());
    fetchMock.on((req) => req.url.includes('storage/v1/b/'), mockGcsMetadata({ exists: true, sizeBytes: 15728640, contentType: 'image/webp' }));
    const res = await callAuthed(
      '/submission/submit_artwork',
      token,
      { assignment_id: 'CAATA3-U01-A01', object_key: objectKey, idempotency_key: `a6-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.code).toBe('upload_size_invalid');
  });

  it('A9: content-type mismatch -> upload_type_mismatch', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a9-${crypto.randomUUID()}`, testEnv);
    const objectKey = await requestUploadFor(testEnv, token);
    fetchMock.on((req) => req.url.includes('oauth2.googleapis.com/token'), mockGoogleOAuthToken());
    fetchMock.on((req) => req.url.includes('storage/v1/b/'), mockGcsMetadata({ exists: true, sizeBytes: 50000, contentType: 'image/png' }));
    const res = await callAuthed(
      '/submission/submit_artwork',
      token,
      { assignment_id: 'CAATA3-U01-A01', object_key: objectKey, idempotency_key: `a9-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.code).toBe('upload_type_mismatch');
  });

  it('A16: missing object_key -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a16-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/submit_artwork', token, { assignment_id: 'x', idempotency_key: 'abcd' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('object_key missing');
  });

  it('A17: missing idempotency_key -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a17-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/submission/submit_artwork',
      token,
      { assignment_id: 'x', object_key: 'submissions/tapappabcdef123456_image.webp' },
      testEnv
    );
    expect(res.status).toBe(400);
  });

  it('A18: unsupported extension -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`a18-${crypto.randomUUID()}`, testEnv);
    const key = 'submissions/tapappabcdef123456_image.tiff';
    const res = await callAuthed('/submission/submit_artwork', token, { assignment_id: 'x', object_key: key, idempotency_key: 'abcd' }, testEnv);
    expect(res.status).toBe(400);
  });
});

describe('POST /submission/list', () => {
  it('LS1: signs submissions and forwards count/total_count/has_more', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.listSubmissions, () => ({
      status: 200,
      body: {
        submissions: [
          { submission_id: 'S1', assignment_id_link: 'A1', status: 'Completed', attempt_number: 1, attempts_remaining: 0, updated_at: 1 },
        ],
        count: 1,
        total_count: 1,
        has_more: false,
      },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`ls1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/list', token, {}, testEnv);
    const body = await readJson(res);
    expect(body.data.submissions[0].submission_id).toBe('S1');
    expect(body.data.count).toBe(1);
    expect(body.data.has_more).toBe(false);
  });

  it('LS3: F5 defensive forwarding — points_awarded on a list row is forwarded, not stripped', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.listSubmissions, () => ({
      status: 200,
      body: {
        submissions: [
          {
            submission_id: 'S1',
            assignment_id_link: 'A1',
            status: 'Completed',
            attempt_number: 1,
            attempts_remaining: 0,
            updated_at: 1,
            points_awarded: 5,
            gems_awarded: 1,
          },
        ],
        count: 1,
        total_count: 1,
        has_more: false,
      },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`ls3-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/list', token, {}, testEnv);
    const body = await readJson(res);
    expect(body.data.submissions[0].points_awarded).toBe(5);
    expect(body.data.submissions[0].gems_awarded).toBe(1);
  });

  it('LS4: empty list', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.listSubmissions, () => ({
      status: 200,
      body: { submissions: [], count: 0, total_count: 0, has_more: false },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`ls4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/list', token, {}, testEnv);
    const body = await readJson(res);
    expect(body.data.submissions).toEqual([]);
  });
});

describe('POST /submission/get', () => {
  it('G1: no context filter is sent to Frappe', async () => {
    fetchMock = installFetchMock();
    let captured: any;
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getSubmission, (body) => {
      captured = body;
      return { status: 200, body: { submission_id: 'S1', assignment_id_link: 'A1', status: 'Completed', attempt_number: 1, attempts_remaining: 0, updated_at: 1 } };
    });
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`g1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/get', token, { submission_id: 'S1' }, testEnv);
    expect(res.status).toBe(200);
    expect(captured).not.toHaveProperty('context');
  });

  it('G2: context provided is sent to Frappe', async () => {
    fetchMock = installFetchMock();
    let captured: any;
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getSubmission, (body) => {
      captured = body;
      return { status: 200, body: { submission_id: 'S1', assignment_id_link: 'A1', status: 'Completed', attempt_number: 1, attempts_remaining: 0, updated_at: 1 } };
    });
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`g2-${crypto.randomUUID()}`, testEnv);
    await callAuthed('/submission/get', token, { submission_id: 'S1', context: 'event' }, testEnv);
    expect(captured.context).toBe('event');
  });

  it('G3: missing submission_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`g3-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/get', token, {}, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('submission_id missing');
  });

  it('G4: NOT_FOUND', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getSubmission, () => ({ status: 404, body: { message: 'not found' } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`g4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/get', token, { submission_id: 'S1' }, testEnv);
    expect(res.status).toBe(404);
  });

  it('G5: invalid context value -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`g5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/submission/get', token, { submission_id: 'S1', context: 'bogus' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.code).toBe('INVALID_INPUT');
  });
});