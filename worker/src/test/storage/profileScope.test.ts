import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { normalizeScopeValue, getProfileScope } from '../../src/storage/profileScope';
import { baseEnv } from '../support/fixtures';
import { installFetchMock, type FetchMockHandle } from '../support/mocks';
import { FRAPPE_METHODS } from '../../src/frappe/mapRequest';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

let fetchMock: FetchMockHandle;
afterEach(() => {
  fetchMock?.restore();
});

const testEnv = baseEnv();

describe('normalizeScopeValue', () => {
  it('returns "" for null', () => {
    expect(normalizeScopeValue(null)).toBe('');
  });
  it('returns "" for undefined', () => {
    expect(normalizeScopeValue(undefined)).toBe('');
  });
  it('trims and lowercases', () => {
    expect(normalizeScopeValue('  Pune ')).toBe('pune');
  });
});

describe('getProfileScope', () => {
  it('caches: calls Frappe once across two calls within TTL', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'SCH-1', grade: '5', assignment_id: 'A1' },
    }));
    const studentId = `scope-${crypto.randomUUID()}`;
    await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 86400 }, studentId);
    await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 86400 }, studentId);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.getProfileScope)).toBe(1);
  });

  it('refetches after cache expiry', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'SCH-1', grade: '5', assignment_id: 'A1' },
    }));
    const studentId = `scope-${crypto.randomUUID()}`;
    await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 10 }, studentId);
    vi.advanceTimersByTime(11_000);
    await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 10 }, studentId);
    expect(fetchMock.callCountFor(FRAPPE_METHODS.getProfileScope)).toBe(2);
  });

  it('assignment_id empty string maps to null', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'SCH-1', grade: '5', assignment_id: '' },
    }));
    const scope = await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 86400 }, `scope-${crypto.randomUUID()}`);
    expect(scope.assignmentId).toBeNull();
  });

  it('assignment_id whitespace-only maps to null', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'SCH-1', grade: '5', assignment_id: '   ' },
    }));
    const scope = await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 86400 }, `scope-${crypto.randomUUID()}`);
    expect(scope.assignmentId).toBeNull();
  });

  it('grade as numeric string coerces to number', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: 'MH', district_id: 'Pune', school_id: 'SCH-1', grade: '5', assignment_id: 'A1' },
    }));
    const scope = await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 86400 }, `scope-${crypto.randomUUID()}`);
    expect(scope.grade).toBe(5);
    expect(typeof scope.grade).toBe('number');
  });

  it('null state/district/school from Frappe do not throw, normalize to ""', async () => {
    fetchMock = installFetchMock();
    fetchMock.onFrappeMethod(FRAPPE_METHODS.getProfileScope, () => ({
      status: 200,
      body: { state_id: null, district_id: null, school_id: null, grade: '5' },
    }));
    const scope = await getProfileScope(testEnv, { PROFILE_SCOPE_TTL_SECONDS: 86400 }, `scope-${crypto.randomUUID()}`);
    expect(scope.state).toBe('');
    expect(scope.district).toBe('');
    expect(scope.school).toBe('');
  });
});
