import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { checkBurst } from '../../cache/rateLimitCache';
import type { RateLimitRule } from '../../config/defaults';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

const WRITE_RULE: RateLimitRule = { max: 20, windowSeconds: 60 };
const READ_RULE: RateLimitRule = { max: 60, windowSeconds: 60 };

describe('checkBurst', () => {
  it('allows calls under the limit, decrementing remaining', async () => {
    const key = `student-${crypto.randomUUID()}`;
    const remainders: number[] = [];
    for (let i = 0; i < 5; i++) {
      const result = await checkBurst(key, 'write', WRITE_RULE);
      expect(result.allowed).toBe(true);
      remainders.push(result.remaining);
    }
    expect(remainders).toEqual([19, 18, 17, 16, 15]);
  });

  it('allows exactly the 20th call with remaining 0', async () => {
    const key = `student-${crypto.randomUUID()}`;
    let last;
    for (let i = 0; i < 20; i++) {
      last = await checkBurst(key, 'write', WRITE_RULE);
    }
    expect(last).toEqual({ allowed: true, remaining: 0 });
  });

  it('denies the 21st call', async () => {
    const key = `student-${crypto.randomUUID()}`;
    for (let i = 0; i < 20; i++) {
      await checkBurst(key, 'write', WRITE_RULE);
    }
    const result = await checkBurst(key, 'write', WRITE_RULE);
    expect(result).toEqual({ allowed: false, remaining: 0 });
  });

  it('remaining never goes negative, even well past the limit', async () => {
    const key = `student-${crypto.randomUUID()}`;
    for (let i = 0; i < 20; i++) {
      await checkBurst(key, 'write', WRITE_RULE);
    }
    for (let i = 0; i < 5; i++) {
      const result = await checkBurst(key, 'write', WRITE_RULE);
      expect(result.remaining).toBe(0);
    }
  });

  it('resets on window rollover', async () => {
    const key = `student-${crypto.randomUUID()}`;
    for (let i = 0; i < 20; i++) {
      await checkBurst(key, 'write', WRITE_RULE);
    }
    vi.advanceTimersByTime(61_000);
    const result = await checkBurst(key, 'write', WRITE_RULE);
    expect(result.allowed).toBe(true);
    expect(result.remaining).toBe(19);
  });

  it('uses independent counters for different bucket ids on the same key', async () => {
    const key = `student-${crypto.randomUUID()}`;
    for (let i = 0; i < 20; i++) {
      await checkBurst(key, 'write', WRITE_RULE);
    }
    const readResult = await checkBurst(key, 'read', READ_RULE);
    expect(readResult.allowed).toBe(true);
  });
});