/**
 * test/handlers/handlers-school.test.ts
 *
 * Covers:
 *  - handlers/schoolHandlers.ts's new CLASS_ID_PATTERN validation (5 chars,
 *    A-Z/2-9 excluding 0/O/1/I), applied to findClassByCode, getClassRoster,
 *    searchStudents, and confirm.
 *  - The existing resolve/findClassByCode/getClassRoster/searchStudents/confirm
 *    happy paths and analytics.noteFrappeCall wiring, following the same
 *    pattern as handlers-profile.test.ts's P6.
 *
 * Requires (not shown in provided files, assumed to exist alongside the rest
 * of the Frappe method map):
 *   FRAPPE_METHODS.resolveSchool / findClassByCode / getClassRoster /
 *   searchStudents / confirmStudent
 *   makeSchoolToken(school, env, ttlSeconds?) in test/support/fixtures.ts,
 *   mirroring makeStudentToken/makePhoneToken exactly (wraps mintSchoolToken).
 *
 * A VALID_CLASS_ID constant is used everywhere a syntactically-valid class
 * code is needed, so these tests don't accidentally depend on any one
 * specific character being excluded/included beyond what CLASS_ID_PATTERN
 * itself defines.
 */

import { describe, it, expect, vi, afterEach } from 'vitest';
import { readJson } from '../support/json';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { handleRequest } from '../../router';
import { baseEnv, makeSchoolToken } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../frappe/mapRequest';

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
  vi.restoreAllMocks();
});

function mergedEnv(overrides?: Record<string, unknown>) {
  return { ...baseEnv(), DB: env.DB, STUDENT_SESSION: env.STUDENT_SESSION, CHAT_SESSION: env.CHAT_SESSION, ...overrides } as any;
}

async function postJson(url: string, body: unknown, headers?: Record<string, string>) {
  return new Request(`https://worker.test${url}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', ...(headers ?? {}) },
    body: JSON.stringify(body),
  });
}

async function callWithSchoolToken(path: string, token: string, body: unknown, testEnv: any) {
  const ctx = createExecutionContext();
  const res = await handleRequest(await postJson(path, body, { Authorization: `Bearer ${token}` }), testEnv, ctx);
  await waitOnExecutionContext(ctx);
  return res;
}

// Syntactically valid under /^[A-HJ-NP-Z2-9]{5}$/ — 5 chars, no 0/O/1/I.
const VALID_CLASS_ID = 'K7M9Q';

const FIND_CLASS_BY_CODE_FIXTURE = {
  class_id: VALID_CLASS_ID,
  grade: '5',
  division: 'A',
  teacher_name: 'Meera Joshi',
  course_vertical_name: 'Coding',
};

const GET_CLASS_ROSTER_FIXTURE = {
  roster: [{ student_id: 'STU-0001', name1: 'Asha Patil', phone_last2: '10' }],
};

const SEARCH_STUDENTS_FIXTURE = {
  results: [{ student_id: 'STU-0001', display_name: 'Asha Patil' }],
  found_via: 'class_roster' as const,
};

const CONFIRM_FIXTURE = {
  student_id: 'STU-0001',
  name: 'Asha Patil',
  grade: '5',
  points: 870,
  gems: 12,
  current_learning_unit: 'LU-0089',
  completed_activities: ['video'],
  last_activity_type: 'video',
  state_id: 'MH',
  district_id: 'Pune',
  school_id: 'SCH-00123',
  state_name: 'Maharashtra',
  district_name: 'Pune',
  school_name: 'Zilla Parishad School',
  course_id: 'CAATA3',
  course_name: 'Coding',
  language: 'mr',
  updated_at: 1731920460,
};

describe('POST /auth/school/resolve', () => {
  it('happy path mints a school token and returns school_name', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.resolveSchool, () => ({
      status: 200,
      body: { school: 'SCH-00123', school_name: 'Zilla Parishad School' },
    }));
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/school/resolve', { school_id: 'SCH-00123' }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.school_name).toBe('Zilla Parishad School');
    expect(typeof body.data.school_token).toBe('string');
    expect(body.data).not.toHaveProperty('classes');
  });

  it('missing school_id -> 400, Frappe never called', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/school/resolve', {}), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('school_id missing');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.resolveSchool)).toBe(0);
  });

  it('blank school_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/school/resolve', { school_id: '   ' }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(400);
  });

  it('analytics.noteFrappeCall wiring records resolveSchool', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.resolveSchool, () => ({
      status: 200,
      body: { school: 'SCH-00123', school_name: 'Zilla Parishad School' },
    }));
    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const ctx = createExecutionContext();
    await handleRequest(await postJson('/auth/school/resolve', { school_id: 'SCH-00123' }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[15]).toBe(FRAPPE_METHODS.resolveSchool);
  });
});

describe('POST /auth/school/find_class_by_code — class id validation', () => {
  it('valid 5-char code (no 0/O/1/I) is forwarded to Frappe', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.findClassByCode, () => ({ status: 200, body: FIND_CLASS_BY_CODE_FIXTURE }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: VALID_CLASS_ID }, testEnv);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.class_id).toBe(VALID_CLASS_ID);
    expect(body.data.teacher_name).toBe('Meera Joshi');
    expect(body.data.course_vertical_name).toBe('Coding');
  });

  it('missing class_id -> 400, Frappe never called', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, {}, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('class_id missing');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.findClassByCode)).toBe(0);
  });

  it('6-character code (old length) -> 400, never forwarded', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: 'K7M9QX' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('class_id is not a valid class code');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.findClassByCode)).toBe(0);
  });

  it('4-character code (too short) -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: 'K7M9' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('class_id is not a valid class code');
  });

  it.each(['0', 'O', '1', 'I'])('code containing excluded character "%s" -> 400', async (badChar) => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const classId = `K7M9${badChar}`;
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: classId }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('class_id is not a valid class code');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.findClassByCode)).toBe(0);
  });

  it('lowercase code -> 400 (codes are uppercase-only)', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: 'k7m9q' }, testEnv);
    expect(res.status).toBe(400);
  });

  it('code with surrounding whitespace is trimmed before validation and accepted', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.findClassByCode, () => ({ status: 200, body: FIND_CLASS_BY_CODE_FIXTURE }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: `  ${VALID_CLASS_ID}  ` }, testEnv);
    expect(res.status).toBe(200);
  });

  it('missing/invalid school token -> 401, Frappe never called', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const ctx = createExecutionContext();
    const res = await handleRequest(await postJson('/auth/school/find_class_by_code', { class_id: VALID_CLASS_ID }), testEnv, ctx);
    await waitOnExecutionContext(ctx);
    expect(res.status).toBe(401);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.findClassByCode)).toBe(0);
  });

  it('class not found for this school -> propagates Frappe error', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.findClassByCode, () => ({
      status: 404,
      body: { message: 'class not found for this school' },
    }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/find_class_by_code', token, { class_id: VALID_CLASS_ID }, testEnv);
    expect(res.status).toBe(404);
  });
});

describe('POST /auth/school/get_class_roster — class id validation', () => {
  it('valid class id returns the denormalized roster', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getClassRoster, () => ({ status: 200, body: GET_CLASS_ROSTER_FIXTURE }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/get_class_roster', token, { class_id: VALID_CLASS_ID }, testEnv);
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.roster).toEqual(GET_CLASS_ROSTER_FIXTURE.roster);
  });

  it('invalid class id shape -> 400, Frappe never called', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/get_class_roster', token, { class_id: 'TOO-LONG-CODE' }, testEnv);
    expect(res.status).toBe(400);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.getClassRoster)).toBe(0);
  });

  it('empty roster is returned as an empty array, not omitted', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getClassRoster, () => ({ status: 200, body: { roster: [] } }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/get_class_roster', token, { class_id: VALID_CLASS_ID }, testEnv);
    const body = await readJson(res);
    expect(body.data.roster).toEqual([]);
  });
});

describe('POST /auth/school/search_students — class id validation', () => {
  it('valid class id, grade, name_query returns results and found_via', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.searchStudents, () => ({ status: 200, body: SEARCH_STUDENTS_FIXTURE }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/search_students',
      token,
      { class_id: VALID_CLASS_ID, grade: '5', name_query: 'Asha' },
      testEnv
    );
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.found_via).toBe('class_roster');
    expect(body.data.results[0].student_id).toBe('STU-0001');
  });

  it('invalid class id shape -> 400 before grade/name_query are even checked', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/search_students', token, { class_id: '00000', grade: '5', name_query: 'Asha' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('class_id is not a valid class code');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.searchStudents)).toBe(0);
  });

  it('missing grade -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/search_students', token, { class_id: VALID_CLASS_ID, name_query: 'Asha' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('grade missing');
  });

  it('missing name_query -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken('/auth/school/search_students', token, { class_id: VALID_CLASS_ID, grade: '5' }, testEnv);
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('name_query missing');
  });

  it('found_via "school_search" is passed through unchanged', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.searchStudents, () => ({
      status: 200,
      body: { results: [{ student_id: 'STU-0002', display_name: 'Rohan Patil' }], found_via: 'school_search' },
    }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/search_students',
      token,
      { class_id: VALID_CLASS_ID, grade: '5', name_query: 'Rohan' },
      testEnv
    );
    const body = await readJson(res);
    expect(body.data.found_via).toBe('school_search');
  });
});

describe('POST /auth/school/confirm — class id validation', () => {
  it('valid class id joins and logs in, minting a student token', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.confirmStudent, () => ({ status: 200, body: CONFIRM_FIXTURE }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/confirm',
      token,
      { class_id: VALID_CLASS_ID, student_id: 'STU-0001', found_via: 'class_roster' },
      testEnv
    );
    expect(res.status).toBe(200);
    const body = await readJson(res);
    expect(body.data.active_student_id).toBe('STU-0001');
    expect(typeof body.data.token).toBe('string');
    expect(body.data.course_id).toBe('CAATA3');
  });

  it('invalid class id shape -> 400, Frappe never called, no token minted', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/confirm',
      token,
      { class_id: 'bad', student_id: 'STU-0001', found_via: 'class_roster' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('class_id is not a valid class code');
    expect(fetchMock.callCountFor(FRAPPE_METHODS.confirmStudent)).toBe(0);
  });

  it('missing student_id -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/confirm',
      token,
      { class_id: VALID_CLASS_ID, found_via: 'class_roster' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toBe('student_id missing');
  });

  it('invalid found_via -> 400', async () => {
    fetchMock = installFetchMock();
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/confirm',
      token,
      { class_id: VALID_CLASS_ID, student_id: 'STU-0001', found_via: 'bogus' },
      testEnv
    );
    expect(res.status).toBe(400);
    const body = await readJson(res);
    expect(body.error.message).toMatch(/found_via must be 'class_roster' or 'school_search'/);
  });

  it('ConflictError (student already in another class) -> 409', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.confirmStudent, () => ({
      status: 409,
      body: { message: 'student is already enrolled in Grade 5 A for this academic year', error_code: 'student_already_in_class' },
    }));
    const testEnv = mergedEnv();
    const token = await makeSchoolToken('SCH-00123', testEnv);
    const res = await callWithSchoolToken(
      '/auth/school/confirm',
      token,
      { class_id: VALID_CLASS_ID, student_id: 'STU-0001', found_via: 'school_search' },
      testEnv
    );
    expect(res.status).toBe(409);
  });

  it('analytics.noteFrappeCall wiring records confirmStudent', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.confirmStudent, () => ({ status: 200, body: CONFIRM_FIXTURE }));
    const writeDataPoint = vi.fn();
    const testEnv = mergedEnv({ REQUEST_ANALYTICS: { writeDataPoint } });
    const token = await makeSchoolToken('SCH-00123', testEnv);
    await callWithSchoolToken(
      '/auth/school/confirm',
      token,
      { class_id: VALID_CLASS_ID, student_id: 'STU-0001', found_via: 'class_roster' },
      testEnv
    );
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[15]).toBe(FRAPPE_METHODS.confirmStudent);
  });
});