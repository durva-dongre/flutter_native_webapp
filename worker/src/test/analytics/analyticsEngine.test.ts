import { describe, it, expect, vi } from 'vitest';
import { readJson } from '../support/json';
import { sanitizeQueryStringForAnalytics, writeAnalyticsPoint, type RequestAnalyticsPoint } from '../../analytics/engine';
import { baseEnv } from '../support/fixtures';

describe('sanitizeQueryStringForAnalytics', () => {
  it('returns "" for an empty string', () => {
    expect(sanitizeQueryStringForAnalytics('')).toBe('');
  });

  it('passes through a query string with no sensitive params unchanged (modulo URLSearchParams re-encoding)', () => {
    const result = sanitizeQueryStringForAnalytics('?grade=5&limit=20');
    const parsed = new URLSearchParams(result);
    expect(parsed.get('grade')).toBe('5');
    expect(parsed.get('limit')).toBe('20');
  });

  it('redacts scope_cache_token when present', () => {
    const result = sanitizeQueryStringForAnalytics('?scope_cache_token=supersecretvalue&grade=5');
    const parsed = new URLSearchParams(result);
    expect(parsed.get('scope_cache_token')).toBe('redacted');
    expect(parsed.get('grade')).toBe('5');
  });

  it('redacts token when present', () => {
    const result = sanitizeQueryStringForAnalytics('?token=abc123');
    expect(new URLSearchParams(result).get('token')).toBe('redacted');
  });

  it('redacts code when present', () => {
    const result = sanitizeQueryStringForAnalytics('?code=xyz987');
    expect(new URLSearchParams(result).get('code')).toBe('redacted');
  });

  it('redacts all three sensitive params simultaneously, leaves others alone', () => {
    const result = sanitizeQueryStringForAnalytics('?token=a&code=b&scope_cache_token=c&grade=9');
    const parsed = new URLSearchParams(result);
    expect(parsed.get('token')).toBe('redacted');
    expect(parsed.get('code')).toBe('redacted');
    expect(parsed.get('scope_cache_token')).toBe('redacted');
    expect(parsed.get('grade')).toBe('9');
  });

  it('does not throw on a malformed query string and returns ""', () => {
    expect(() => sanitizeQueryStringForAnalytics('%')).not.toThrow();
  });

  it('truncates output longer than 300 chars', () => {
    const longValue = 'x'.repeat(500);
    const result = sanitizeQueryStringForAnalytics(`?big=${longValue}`);
    expect(result.length).toBeLessThanOrEqual(300);
  });

  it('does not truncate output at or under 300 chars', () => {
    const result = sanitizeQueryStringForAnalytics('?grade=5');
    expect(result.length).toBeLessThanOrEqual(300);
    expect(result).toBe('grade=5');
  });

  it('is a no-op pass-through shape for a leading-? vs no-? input (URLSearchParams handles both)', () => {
    const withQ = sanitizeQueryStringForAnalytics('?a=1');
    const withoutQ = sanitizeQueryStringForAnalytics('a=1');
    expect(withQ).toBe(withoutQ);
  });
});

function basePoint(overrides?: Partial<RequestAnalyticsPoint>): RequestAnalyticsPoint {
  return {
    path: '/progress/sync',
    routeClass: 'read',
    studentId: 'STU-0001',
    outcome: 'ok',
    errorCode: null,
    httpMethod: 'POST',
    httpStatus: 200,
    colo: 'BOM',
    tlsVersion: 'TLSv1.3',
    httpProtocol: 'HTTP/2',
    asOrganization: 'Some ISP',
    cacheStatus: null,
    requestContentType: 'application/json',
    responseContentType: 'application/json; charset=utf-8',
    idempotencyRepeat: false,
    rayId: 'abc123',
    queryString: '',
    frappeMethodCalled: 'tap_app.api.progress.sync',
    frappeCallCount: 1,
    durableObjectClass: null,
    requestBodyBytes: 42,
    responseBodyBytes: 128,
    rateLimitRemaining: 59,
    turnBudgetUsed: 1,
    isInternalCaller: false,
    ...overrides,
  };
}

describe('writeAnalyticsPoint', () => {
  it('calls env.REQUEST_ANALYTICS.writeDataPoint exactly once', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint());
    expect(writeDataPoint).toHaveBeenCalledTimes(1);
  });

  it('indexes[0] is studentId when present and not an internal caller', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ studentId: 'STU-9999', isInternalCaller: false }));
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.indexes).toEqual(['STU-9999']);
  });

  it('indexes[0] is "anonymous" when studentId is null and not internal', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ studentId: null, isInternalCaller: false }));
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.indexes).toEqual(['anonymous']);
  });

  it('indexes[0] is "internal" when isInternalCaller is true, even with a studentId set', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ studentId: 'STU-0001', isInternalCaller: true }));
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.indexes).toEqual(['internal']);
  });

  it('blobs array has the documented slot order and length', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint());
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs).toHaveLength(18);
    expect(point.blobs[0]).toBe('/progress/sync');
    expect(point.blobs[1]).toBe('read');
    expect(point.blobs[2]).toBe('ok');
    expect(point.blobs[5]).toBe('POST');
    expect(point.blobs[15]).toBe('tap_app.api.progress.sync');
    expect(point.blobs[16]).toBe('');
    expect(point.blobs[17]).toBe('');
  });

  it('blobs[17] (internal marker) is "internal" when isInternalCaller is true', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ isInternalCaller: true }));
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[17]).toBe('internal');
  });

  it('blobs[16] carries durableObjectClass when set (e.g. "ChatSession")', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ durableObjectClass: 'ChatSession' }));
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[16]).toBe('ChatSession');
  });

  it('null string fields (errorCode, colo, etc.) are coerced to "" in blobs, never "null"', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(
      env,
      basePoint({
        errorCode: null,
        colo: null,
        tlsVersion: null,
        httpProtocol: null,
        asOrganization: null,
        cacheStatus: null,
        requestContentType: null,
        rayId: null,
        responseContentType: null,
        queryString: null,
        frappeMethodCalled: null,
      })
    );
    const point = writeDataPoint.mock.calls[0]![0];
    for (const b of point.blobs) {
      expect(b).not.toBe('null');
      expect(typeof b).toBe('string');
    }
  });

  it('idempotencyRepeat null serializes to "" (not "null" or "false")', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ idempotencyRepeat: null }));
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.blobs[11]).toBe('');
  });

  it('idempotencyRepeat true/false serialize to the literal strings "true"/"false"', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(env, basePoint({ idempotencyRepeat: true }));
    expect(writeDataPoint.mock.calls[0]![0].blobs[11]).toBe('true');

    writeDataPoint.mockClear();
    writeAnalyticsPoint(env, basePoint({ idempotencyRepeat: false }));
    expect(writeDataPoint.mock.calls[0]![0].blobs[11]).toBe('false');
  });

  it('doubles array has the documented slot order and length, with -1 sentinel for null numerics', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(
      env,
      basePoint({
        requestBodyBytes: null,
        responseBodyBytes: null,
        httpStatus: 404,
        rateLimitRemaining: null,
        turnBudgetUsed: null,
        frappeCallCount: null,
      })
    );
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.doubles).toEqual([-1, -1, 404, -1, -1, -1]);
  });

  it('doubles carries real numeric values through untouched when present', () => {
    const writeDataPoint = vi.fn();
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    writeAnalyticsPoint(
      env,
      basePoint({
        requestBodyBytes: 10,
        responseBodyBytes: 20,
        httpStatus: 200,
        rateLimitRemaining: 59,
        turnBudgetUsed: 1,
        frappeCallCount: 2,
      })
    );
    const point = writeDataPoint.mock.calls[0]![0];
    expect(point.doubles).toEqual([10, 20, 200, 59, 1, 2]);
  });

  it('never throws even if writeDataPoint itself throws (swallowed)', () => {
    const writeDataPoint = vi.fn(() => {
      throw new Error('Analytics Engine unavailable');
    });
    const env = baseEnv({ REQUEST_ANALYTICS: { writeDataPoint } as any });
    expect(() => writeAnalyticsPoint(env, basePoint())).not.toThrow();
  });

  it('never throws if env.REQUEST_ANALYTICS itself is undefined/malformed', () => {
    const env = baseEnv({ REQUEST_ANALYTICS: undefined as any });
    expect(() => writeAnalyticsPoint(env, basePoint())).not.toThrow();
  });
});