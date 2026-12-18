import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeStudentToken } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../frappe/mapRequest';
import { readJson } from '../support/json';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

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

describe('POST /progress/submit_video_watched', () => {
  it('V1: first watch', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: { points_awarded: 10, points_total: 870, updated_at: 1731920460 },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'LU-0088', video_id: 'VC-0012', watched: true, idempotency_key: 'video:f3a9c1' },
      testEnv
    );
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data).toEqual({
      points_awarded: 10,
      points_total: 870,
      // 870 >= platinum's min (300), so this is correctly "platinum" —
      // see constants/pointTiers.ts: bronze 0 / silver 100 / gold 200 / platinum 300.
      points_tier: 'platinum',
      context: 'program',
      repeat: false,
      updated_at: 1731920460,
    });
  });

  it('V2: watched:false', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: { points_awarded: 0, points_total: 860, updated_at: 1731920460 },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v2-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'LU-0088', video_id: 'VC-0012', watched: false, idempotency_key: 'video:v2key1' },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.points_awarded).toBe(0);
  });

  it('V3: idempotent double-tap, Frappe called once', async () => {
    fetchMock = installFetchMock();
    let call = 0;
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => {
      call++;
      return { status: 200, body: { points_awarded: call, points_total: 870, updated_at: 1731920460 } };
    });
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v3-${crypto.randomUUID()}`, testEnv);
    const reqBody = { unit_id: 'LU-0088', video_id: 'VC-0012', watched: true, idempotency_key: 'video:v3key1' };
    const first = await callAuthed('/progress/submit_video_watched', token, reqBody, testEnv);
    const second = await callAuthed('/progress/submit_video_watched', token, reqBody, testEnv);
    const firstBody = await readJson(first);
    const secondBody = await readJson(second);
    expect(firstBody.data).toEqual({ ...secondBody.data, repeat: false });
    expect(secondBody.data.repeat).toBe(true);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.submitVideoWatched)).toBe(1);
  });

  it('V4: fresh idempotency key but Frappe reports repeat:true -> OR wins', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: { points_awarded: 0, points_total: 870, updated_at: 1690000000, repeat: true },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'LU-0088', video_id: 'VC-0012', watched: true, idempotency_key: `fresh-${crypto.randomUUID()}` },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.repeat).toBe(true);
  });

  it('V5: event context, unit_completed only, no course_completed/next_learning_unit_id keys', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: { points_awarded: 10, points_total: 870, updated_at: 1731920460, unit_completed: true },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'LU-0088', video_id: 'VC-0012', watched: true, idempotency_key: `v5key-${crypto.randomUUID()}`, context: 'event' },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.unit_completed).toBe(true);
    expect(body.data).not.toHaveProperty('course_completed');
    expect(body.data).not.toHaveProperty('next_learning_unit_id');
  });

  it('V6: program, unit+course completed, no next_learning_unit_id', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: { points_awarded: 10, points_total: 870, updated_at: 1731920460, unit_completed: true, course_completed: true },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v6-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'LU-0088', video_id: 'VC-0012', watched: true, idempotency_key: `v6key-${crypto.randomUUID()}` },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.unit_completed).toBe(true);
    expect(body.data.course_completed).toBe(true);
    expect(body.data).not.toHaveProperty('next_learning_unit_id');
  });

  it('V7: program, unit completed, course not, next_learning_unit_id present', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: {
        points_awarded: 10,
        points_total: 870,
        updated_at: 1731920460,
        unit_completed: true,
        course_completed: false,
        next_learning_unit_id: 'LU-0090',
      },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v7-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'LU-0088', video_id: 'VC-0012', watched: true, idempotency_key: `v7key-${crypto.randomUUID()}` },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.unit_completed).toBe(true);
    expect(body.data.course_completed).toBe(false);
    expect(body.data.next_learning_unit_id).toBe('LU-0090');
  });

  it('V8: missing unit_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v8-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { video_id: 'x', watched: true, idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('unit_id missing');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.submitVideoWatched)).toBe(0);
  });

  it('V9: missing video_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v9-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', watched: true, idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('video_id missing');
  });

  it('V10: watched as string -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v10-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: 'true', idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('watched missing or not boolean');
  });

  it('V11: idempotency_key too short -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v11-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: 'ab' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('idempotency_key missing or invalid');
  });

  it('V12: invalid context -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v12-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: 'abcd', context: 'practice' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/context must be "program" or "event"/);
  });

  it('V13: NOT_FOUND from Frappe', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 404,
      body: { message: 'no video is configured for this unit' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v13-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: `v13-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(404);
    const body = await readJson(res);
    expect(body.error.code).toBe('NOT_FOUND');
  });

  it('V14: STUDENT_NOT_FOUND', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 400,
      body: { error_code: 'student_not_found' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v14-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: `v14-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(404);
    const body = await readJson(res);
    expect(body.error.code).toBe('STUDENT_NOT_FOUND');
  });

  it('V15: CONFLICT when video cap reached', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({ status: 409, body: { message: 'cap reached' } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v15-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: `v15-${crypto.randomUUID()}` },
      testEnv
    );
    expect(res.status).toBe(409);
  });

  it('V16: write-class rate limit', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, () => ({
      status: 200,
      body: { points_awarded: 1, points_total: 1, updated_at: 1 },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v16-${crypto.randomUUID()}`, testEnv);
    let lastRes;
    for (let i = 0; i < 21; i++) {
      lastRes = await callAuthed(
        '/progress/submit_video_watched',
        token,
        { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: `v16-${i}-${crypto.randomUUID()}` },
        testEnv
      );
    }
    expect(lastRes!.status).toBe(429);
  });

  it('V17: context omitted defaults to program, sent to Frappe', async () => {
    fetchMock = installFetchMock();
    let capturedContext: string | undefined;
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitVideoWatched, (body) => {
      capturedContext = body.context;
      return { status: 200, body: { points_awarded: 1, points_total: 1, updated_at: 1 } };
    });
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`v17-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_video_watched',
      token,
      { unit_id: 'x', video_id: 'y', watched: true, idempotency_key: `v17-${crypto.randomUUID()}` },
      testEnv
    );
    const body = await readJson(res);
    expect(capturedContext).toBe('program');
    expect(body.data.context).toBe('program');
  });
});

describe('POST /progress/submit_quiz', () => {
  it('Q1: all correct', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitQuiz, () => ({
      status: 200,
      body: { quiz_id: 'QZ-0012', correct_count: 2, total_count: 2, points_awarded: 2, points_total: 1262, updated_at: 1 },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_quiz',
      token,
      {
        unit_id: 'x',
        quiz_id: 'QZ-0012',
        answers: [
          { question_id: 'Q1', selected_key: '1' },
          { question_id: 'Q2', selected_key: '2' },
        ],
        idempotency_key: `q1-${crypto.randomUUID()}`,
      },
      testEnv
    );
    const body = await readJson(res);
    // 1262 points -> platinum (min 300), not bronze.
    expect(body.data.points_tier).toBe('platinum');
    expect(body.data.correct_count).toBe(2);
  });

  it('Q6: malformed selected_key with leading zero -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q6-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_quiz',
      token,
      { unit_id: 'x', quiz_id: 'y', answers: [{ question_id: 'QN0042', selected_key: '01' }], idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/numeric selected_key/);
  });

  it('Q7: non-numeric selected_key -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q7-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_quiz',
      token,
      { unit_id: 'x', quiz_id: 'y', answers: [{ question_id: 'Q1', selected_key: 'a' }], idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
  });

  it('Q8: selected_key "0" is rejected', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q8-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_quiz',
      token,
      { unit_id: 'x', quiz_id: 'y', answers: [{ question_id: 'Q1', selected_key: '0' }], idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
  });

  it('Q9: empty answers -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q9-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_quiz',
      token,
      { unit_id: 'x', quiz_id: 'y', answers: [], idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('answers missing or empty');
  });

  it('Q10: answers missing entirely -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q10-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/submit_quiz', token, { unit_id: 'x', quiz_id: 'y', idempotency_key: 'abcd' }, testEnv);
    expect(res.status).toBe(400);
  });

  it('Q12: missing quiz_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q12-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed(
      '/progress/submit_quiz',
      token,
      { unit_id: 'x', answers: [{ question_id: 'Q1', selected_key: '1' }], idempotency_key: 'abcd' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('quiz_id missing');
  });

  it('Q13: idempotent double-submit', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.submitQuiz, () => ({
      status: 200,
      body: { quiz_id: 'QZ', correct_count: 1, total_count: 1, points_awarded: 1, points_total: 1, updated_at: 1 },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`q13-${crypto.randomUUID()}`, testEnv);
    const reqBody = {
      unit_id: 'x',
      quiz_id: 'QZ',
      answers: [{ question_id: 'Q1', selected_key: '1' }],
      idempotency_key: `q13-${crypto.randomUUID()}`,
    };
    await callAuthed('/progress/submit_quiz', token, reqBody, testEnv);
    const second = await callAuthed('/progress/submit_quiz', token, reqBody, testEnv);
    const secondBody = await readJson(second);
    expect(secondBody.data.repeat).toBe(true);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.submitQuiz)).toBe(1);
  });
});

describe('POST /progress/sync', () => {
  it('S1: first sync, omitted last_updated', async () => {
    fetchMock = installFetchMock();
    let capturedLastUpdated: number | undefined;
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, (body) => {
      capturedLastUpdated = body.last_updated;
      return {
        status: 200,
        body: { changed: true, updated_at: 1731900000, points: 540, gems: 90, current_learning_unit: 'LU-0033', last_activity_type: 'quiz' },
      };
    });
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, {}, testEnv);
    const body = await readJson(res);
    expect(capturedLastUpdated).toBe(0);
    expect(body.data).not.toHaveProperty('last_submission');
    // 540 points -> platinum (min 300), not bronze.
    expect(body.data.points_tier).toBe('platinum');
  });

  it('S2: last_updated null treated like omitted', async () => {
    fetchMock = installFetchMock();
    let capturedLastUpdated: number | undefined;
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, (body) => {
      capturedLastUpdated = body.last_updated;
      return { status: 200, body: { changed: false, updated_at: 1 } };
    });
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s2-${crypto.randomUUID()}`, testEnv);
    await callAuthed('/progress/sync', token, { last_updated: null }, testEnv);
    expect(capturedLastUpdated).toBe(0);
  });

  it('S3: nothing changed response has only changed/updated_at', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, () => ({ status: 200, body: { changed: false, updated_at: 1731920460 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s3-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: 1731920460 }, testEnv);
    const body = await readJson(res);
    expect(body.data).toEqual({ changed: false, updated_at: 1731920460 });
  });

  it('S4: unchanged but status present is forwarded', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, () => ({
      status: 200,
      body: { changed: false, updated_at: 1, status: 'active' },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: 1 }, testEnv);
    const body = await readJson(res);
    expect(body.data.status).toBe('active');
  });

  it('S5: does not conflate submission.points (the grade) with points_awarded (the reward)', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, () => ({
      status: 200,
      body: {
        changed: true,
        updated_at: 1,
        points: 500,
        gems: 1,
        current_learning_unit: 'LU',
        last_activity_type: 'submission',
        last_submission: {
          submission_id: 'SUB-0503',
          assignment_id_link: 'A1',
          status: 'Completed',
          points: 8,
          points_awarded: 10,
          gems_awarded: 1,
          context: 'program',
          unit_completed: true,
          course_completed: false,
          next_learning_unit_id: 'LU-0090',
          attempt_number: 1,
          attempts_remaining: 0,
          updated_at: 1,
        },
      },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: 0 }, testEnv);
    const body = await readJson(res);
    expect(body.data.last_submission.points).toBe(8);
    expect(body.data.last_submission.points_awarded).toBe(10);
  });

  it('S6: explicit zero reward is preserved, not stripped', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, () => ({
      status: 200,
      body: {
        changed: true,
        updated_at: 1,
        points: 10,
        gems: 1,
        last_submission: {
          submission_id: 'SUB-1',
          assignment_id_link: 'A1',
          status: 'Completed',
          result_status: 'Success - Flagged',
          points_awarded: 0,
          gems_awarded: 0,
          attempt_number: 1,
          attempts_remaining: 0,
          updated_at: 1,
        },
      },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s6-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: 0 }, testEnv);
    const body = await readJson(res);
    expect(body.data.last_submission.points_awarded).toBe(0);
    expect(body.data.last_submission.gems_awarded).toBe(0);
  });

  it('S10/S11: completed_activities passthrough only within changed:true branch', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, () => ({
      status: 200,
      body: { changed: true, updated_at: 1, points: 1, gems: 1, completed_activities: ['video', 'quiz'] },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s10-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: 0 }, testEnv);
    const body = await readJson(res);
    expect(body.data.completed_activities).toEqual(['video', 'quiz']);

    fetchMock.reset();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.progressSync, () => ({ status: 200, body: { changed: false, updated_at: 1 } }));
    const res2 = await callAuthed('/progress/sync', token, { last_updated: 1 }, testEnv);
    const body2 = await readJson(res2);
    expect(body2.data).not.toHaveProperty('completed_activities');
  });

  it('S12: last_updated as string -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s12-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: '1730764800' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/last_updated must be an integer/);
  });

  it('S13: last_updated as float -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`s13-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/sync', token, { last_updated: 1.5 }, testEnv);
    expect(res.status).toBe(400);
  });
});

describe('POST /progress/last_submission', () => {
  it('L1: no update -> no last_submission key', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.lastSubmission, () => ({
      status: 200,
      body: { has_update: false, points: 1262, gems: 340 },
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`l1-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/last_submission', token, { last_updated: 1730764800 }, testEnv);
    const body = await readJson(res);
    // 1262 points -> platinum, not bronze.
    expect(body.data).toEqual({ has_update: false, points: 1262, points_tier: 'platinum', gems: 340 });
    expect(body.data).not.toHaveProperty('last_submission');
  });

  it('L3: first call ever, points 0 -> tier bronze', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.lastSubmission, () => ({ status: 200, body: { has_update: false, points: 0, gems: 0 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`l3-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/last_submission', token, {}, testEnv);
    const body = await readJson(res);
    expect(body.data.points_tier).toBe('bronze');
  });

  it('L4: has_update:true but last_submission omitted -> no last_submission key', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.lastSubmission, () => ({ status: 200, body: { has_update: true, points: 5, gems: 1 } }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`l4-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/last_submission', token, {}, testEnv);
    const body = await readJson(res);
    expect(body.data).not.toHaveProperty('last_submission');
  });

  it('L5: never includes current_learning_unit/last_activity_type/status/course_completed', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.lastSubmission, () => ({
      status: 200,
      body: { has_update: false, points: 1, gems: 1, current_learning_unit: 'x', status: 'y', course_completed: true } as any,
    }));
    const testEnv = mergedEnv();
    const token = await makeStudentToken(`l5-${crypto.randomUUID()}`, testEnv);
    const res = await callAuthed('/progress/last_submission', token, {}, testEnv);
    const body = await readJson(res);
    expect(body.data).not.toHaveProperty('current_learning_unit');
    expect(body.data).not.toHaveProperty('last_activity_type');
    expect(body.data).not.toHaveProperty('status');
    expect(body.data).not.toHaveProperty('course_completed');
  });
});