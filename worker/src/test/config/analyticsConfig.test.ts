import { describe, it, expect } from 'vitest';
import { resolveAnalyticsConfig, DEFAULT_ANALYTICS_CONFIG, type AnalyticsConfigEnv } from '../../src/config/analytics';

describe('resolveAnalyticsConfig', () => {
  it.each([
    ['sessionIdleTimeoutMs', 'SESSION_IDLE_TIMEOUT_MS', '5000', 5000, '-5'],
    ['sessionMaxLifetimeMs', 'SESSION_MAX_LIFETIME_MS', '7200000', 7200000, 'abc'],
    ['chatIdleTimeoutMs', 'CHAT_IDLE_TIMEOUT_MS', '10000', 10000, '0'],
    ['chatMaxHistoryTurns', 'CHAT_MAX_HISTORY_TURNS', '20', 20, '-1'],
    ['chatMaxExchangesPerSession', 'CHAT_MAX_EXCHANGES_PER_SESSION', '50', 50, '-1'],
    ['chatMaxExchangesPerStudentPerDay', 'CHAT_MAX_EXCHANGES_PER_STUDENT_PER_DAY', '200', 200, '-1'],
    ['chatMaxContextBytes', 'CHAT_MAX_CONTEXT_BYTES', '4096', 4096, '-1'],
    ['bqFlushRetryDelayMs', 'BQ_FLUSH_RETRY_DELAY_MS', '90000', 90000, '-1'],
    ['bqDailyByteBudget', 'BQ_DAILY_BYTE_BUDGET', '555', 555, '-1'],
    ['maxTapsPerRow', 'MAX_TAPS_PER_ROW', '300', 300, '-1'],
    ['bqWriteTimeoutMs', 'BQ_WRITE_TIMEOUT_MS', '9999', 9999, '0'],
  ] as const)('%s: valid, missing, invalid', (field, envKey, validRaw, validExpected, invalidRaw) => {
    const validEnv = { [envKey]: validRaw } as AnalyticsConfigEnv;
    expect((resolveAnalyticsConfig(validEnv) as any)[field]).toBe(validExpected);

    const missingEnv = {} as AnalyticsConfigEnv;
    expect((resolveAnalyticsConfig(missingEnv) as any)[field]).toBe((DEFAULT_ANALYTICS_CONFIG as any)[field]);

    const invalidEnv = { [envKey]: invalidRaw } as AnalyticsConfigEnv;
    expect((resolveAnalyticsConfig(invalidEnv) as any)[field]).toBe((DEFAULT_ANALYTICS_CONFIG as any)[field]);
  });

  describe('bqMaxFlushRetries (nonNegativeIntegerOr — zero is valid, unlike positiveNumberOr fields)', () => {
    it('accepts a valid positive integer string', () => {
      expect(resolveAnalyticsConfig({ BQ_MAX_FLUSH_RETRIES: '3' }).bqMaxFlushRetries).toBe(3);
    });
    it('accepts "0" as a valid value', () => {
      expect(resolveAnalyticsConfig({ BQ_MAX_FLUSH_RETRIES: '0' }).bqMaxFlushRetries).toBe(0);
    });
    it('falls back to default when missing', () => {
      expect(resolveAnalyticsConfig({}).bqMaxFlushRetries).toBe(DEFAULT_ANALYTICS_CONFIG.bqMaxFlushRetries);
    });
    it('rejects a negative value', () => {
      expect(resolveAnalyticsConfig({ BQ_MAX_FLUSH_RETRIES: '-1' }).bqMaxFlushRetries).toBe(
        DEFAULT_ANALYTICS_CONFIG.bqMaxFlushRetries
      );
    });
    it('rejects a non-integer value', () => {
      expect(resolveAnalyticsConfig({ BQ_MAX_FLUSH_RETRIES: '1.5' }).bqMaxFlushRetries).toBe(
        DEFAULT_ANALYTICS_CONFIG.bqMaxFlushRetries
      );
    });
  });
});
