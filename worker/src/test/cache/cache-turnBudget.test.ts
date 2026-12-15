import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { checkAndIncrementTurn } from '../../src/cache/turnBudget';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

describe('caches.open runtime compatibility', () => {
  it("caches.open works in the test runtime (documents the known *.workers.dev incompatibility described in this file's own docblock, which this suite cannot reproduce)", async () => {
    await expect(caches.open('turn-budget-selftest')).resolves.toBeTruthy();
  });
});

describe('checkAndIncrementTurn', () => {
  it('allows calls under budget and increments the count', async () => {
    const key = `student-${crypto.randomUUID()}`;
    const result = await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    expect(result).toEqual({ allowed: true, count: 1, maxCalls: 2 });
  });

  it('allows the call exactly at budget', async () => {
    const key = `student-${crypto.randomUUID()}`;
    await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    const second = await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    expect(second).toEqual({ allowed: true, count: 2, maxCalls: 2 });
  });

  it('denies over budget, with count held at the last allowed value', async () => {
    const key = `student-${crypto.randomUUID()}`;
    await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    const third = await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    expect(third).toEqual({ allowed: false, count: 2, maxCalls: 2 });
  });

  it('resets on window rollover', async () => {
    const key = `student-${crypto.randomUUID()}`;
    await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    vi.advanceTimersByTime(121_000);
    const result = await checkAndIncrementTurn(key, '/auth/redeem', { '/auth/redeem': 2 }, 1, 120);
    expect(result).toEqual({ allowed: true, count: 1, maxCalls: 2 });
  });

  it('uses defaultBudget for a route not in the turnBudgets map', async () => {
    const key = `student-${crypto.randomUUID()}`;
    const first = await checkAndIncrementTurn(key, '/unlisted/route', {}, 1, 120);
    expect(first).toEqual({ allowed: true, count: 1, maxCalls: 1 });
    const second = await checkAndIncrementTurn(key, '/unlisted/route', {}, 1, 120);
    expect(second.allowed).toBe(false);
  });

  it('uses independent counters for different identityKeys on the same route', async () => {
    const keyA = `student-a-${crypto.randomUUID()}`;
    const keyB = `student-b-${crypto.randomUUID()}`;
    await checkAndIncrementTurn(keyA, '/auth/redeem', { '/auth/redeem': 1 }, 1, 120);
    const resultB = await checkAndIncrementTurn(keyB, '/auth/redeem', { '/auth/redeem': 1 }, 1, 120);
    expect(resultB.allowed).toBe(true);
    expect(resultB.count).toBe(1);
  });
});
