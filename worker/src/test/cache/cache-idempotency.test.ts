import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { withIdempotency } from '../../src/cache/idempotency';

beforeEach(() => {
  vi.useFakeTimers();
});
afterEach(() => {
  vi.useRealTimers();
});

describe('withIdempotency', () => {
  it('executes fn on the first call', async () => {
    const fn = vi.fn().mockResolvedValue({ x: 1 });
    const result = await withIdempotency('route1', 'STU-1', 'key-abc1', 3600, fn);
    expect(result).toEqual({ result: { x: 1 }, repeat: false });
    expect(fn).toHaveBeenCalledTimes(1);
  });

  it('returns the cached result and repeat:true on a second call with the same key, without re-invoking fn', async () => {
    const fn = vi.fn().mockResolvedValue({ x: 1 });
    await withIdempotency('route1', 'STU-1', 'key-abc1', 3600, fn);
    const second = await withIdempotency('route1', 'STU-1', 'key-abc1', 3600, fn);
    expect(second).toEqual({ result: { x: 1 }, repeat: true });
    expect(fn).toHaveBeenCalledTimes(1);
  });

  it('executes independently for a different idempotencyKey', async () => {
    const fn1 = vi.fn().mockResolvedValue({ x: 1 });
    const fn2 = vi.fn().mockResolvedValue({ x: 2 });
    await withIdempotency('route1', 'STU-1', 'key-abc1', 3600, fn1);
    const result = await withIdempotency('route1', 'STU-1', 'key-abc2', 3600, fn2);
    expect(result).toEqual({ result: { x: 2 }, repeat: false });
    expect(fn2).toHaveBeenCalledTimes(1);
  });

  it('executes independently for a different studentId', async () => {
    const fn1 = vi.fn().mockResolvedValue({ x: 1 });
    const fn3 = vi.fn().mockResolvedValue({ x: 3 });
    await withIdempotency('route1', 'STU-1', 'key-abc1', 3600, fn1);
    const result = await withIdempotency('route1', 'STU-2', 'key-abc1', 3600, fn3);
    expect(result).toEqual({ result: { x: 3 }, repeat: false });
    expect(fn3).toHaveBeenCalledTimes(1);
  });

  it('executes independently for a different route', async () => {
    const fn1 = vi.fn().mockResolvedValue({ x: 1 });
    const fn4 = vi.fn().mockResolvedValue({ x: 4 });
    await withIdempotency('route1', 'STU-1', 'key-abc1', 3600, fn1);
    const result = await withIdempotency('route2', 'STU-1', 'key-abc1', 3600, fn4);
    expect(result).toEqual({ result: { x: 4 }, repeat: false });
    expect(fn4).toHaveBeenCalledTimes(1);
  });

  it('re-executes after TTL expiry', async () => {
    const fn = vi.fn().mockResolvedValueOnce({ x: 1 }).mockResolvedValueOnce({ x: 2 });
    const uniqueKey = `expiry-key-${crypto.randomUUID()}`;
    await withIdempotency('route1', 'STU-1', uniqueKey, 3600, fn);
    vi.advanceTimersByTime(3601_000);
    const second = await withIdempotency('route1', 'STU-1', uniqueKey, 3600, fn);
    expect(second.repeat).toBe(false);
    expect(fn).toHaveBeenCalledTimes(2);
  });

  it('sweep of many expired entries does not break a fresh call', async () => {
    const uniqueRoute = `sweep-route-${crypto.randomUUID()}`;
    // Insert 501 distinct, already-expired-after-advance entries.
    for (let i = 0; i < 501; i++) {
      await withIdempotency(uniqueRoute, 'STU-1', `key-${i}`, 1, vi.fn().mockResolvedValue({}));
    }
    vi.advanceTimersByTime(2000);
    const fn = vi.fn().mockResolvedValue({ fresh: true });
    const result = await withIdempotency(uniqueRoute, 'STU-1', 'fresh-key', 3600, fn);
    expect(result).toEqual({ result: { fresh: true }, repeat: false });
  });

  it('does not cache a result when fn throws, and re-invokes fn on retry', async () => {
    const uniqueKey = `throw-key-${crypto.randomUUID()}`;
    const fn = vi.fn().mockRejectedValueOnce(new Error('boom')).mockResolvedValueOnce({ ok: true });
    await expect(withIdempotency('route1', 'STU-1', uniqueKey, 3600, fn)).rejects.toThrow('boom');
    const second = await withIdempotency('route1', 'STU-1', uniqueKey, 3600, fn);
    expect(second).toEqual({ result: { ok: true }, repeat: false });
    expect(fn).toHaveBeenCalledTimes(2);
  });
});
