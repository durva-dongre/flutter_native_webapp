import { describe, it, expect, vi, afterEach } from 'vitest';
import { env, createExecutionContext, waitOnExecutionContext } from 'cloudflare:test';
import { enforceRateLimit } from '../../util/rateLimit';
import * as turnBudgetModule from '../../cache/turnBudget';
import { createAnalyticsContext } from '../../router';
import { baseEnv } from '../support/fixtures';

afterEach(() => {
  vi.restoreAllMocks();
});

function mergedEnv() {
  return { ...baseEnv(), DB: env.DB } as any;
}

describe('enforceRateLimit', () => {
  it('legacy call shape (no routePath/analytics/ctx) enforces burst only, never touches turn-budget', async () => {
    const testEnv = mergedEnv();
    const spy = vi.spyOn(turnBudgetModule, 'checkAndIncrementTurn');
    const studentId = `rl-${crypto.randomUUID()}`;
    // No ExecutionContext is created or needed here: this call path passes no ctx,
    // so config() never schedules a ctx.waitUntil'd D1 refresh and there is nothing
    // to drain afterward.
    await expect(enforceRateLimit(testEnv, studentId, 'write')).resolves.toBeUndefined();
    expect(spy).not.toHaveBeenCalled();
  });

  it('throws rateLimited once burst is exceeded with no routePath', async () => {
    const testEnv = mergedEnv();
    const studentId = `rl-${crypto.randomUUID()}`;
    const ctx = createExecutionContext();
    for (let i = 0; i < 20; i++) {
      await enforceRateLimit(testEnv, studentId, 'write', undefined, undefined, ctx);
    }
    await expect(enforceRateLimit(testEnv, studentId, 'write', undefined, undefined, ctx)).rejects.toThrow(
      /rate limit exceeded for write/
    );
    // REQUIRED: every call above passed a real ExecutionContext, and enforceRateLimit's
    // internal config() call may have scheduled a ctx.waitUntil'd D1 refresh on it. This
    // must be drained before the test ends, or the pending waitUntil work leaks past this
    // test's teardown and corrupts the isolated-storage stack frame for a LATER,
    // unrelated test (surfacing as "Isolated storage failed" there instead of here).
    await waitOnExecutionContext(ctx);
  });

  it('with routePath + analytics on a budgeted route: notes rate limit and turn budget, throws once exceeded', async () => {
    const testEnv = mergedEnv();
    const studentId = `rl-${crypto.randomUUID()}`;
    const analytics = createAnalyticsContext();
    const noteRateSpy = vi.spyOn(analytics, 'noteRateLimit');
    const noteTurnSpy = vi.spyOn(analytics, 'noteTurnBudget');
    const ctx = createExecutionContext();

    await enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', analytics, ctx);
    expect(noteRateSpy).toHaveBeenCalled();
    expect(noteTurnSpy).toHaveBeenCalledWith(1);

    await enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', analytics, ctx);
    expect(noteTurnSpy).toHaveBeenCalledWith(2);

    await expect(
      enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', analytics, ctx)
    ).rejects.toThrow(/turn budget exceeded for \/submission\/do_later/);

    await waitOnExecutionContext(ctx);
  });

  it('burst check runs before turn-budget check (short-circuits)', async () => {
    const testEnv = mergedEnv();
    const studentId = `rl-${crypto.randomUUID()}`;
    const ctx = createExecutionContext();
    for (let i = 0; i < 20; i++) {
      await enforceRateLimit(testEnv, studentId, 'write', undefined, undefined, ctx);
    }
    const spy = vi.spyOn(turnBudgetModule, 'checkAndIncrementTurn');
    await expect(enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', undefined, ctx)).rejects.toThrow();
    expect(spy).not.toHaveBeenCalled();
    await waitOnExecutionContext(ctx);
  });

  it('skips turn-budget logic entirely for a route not in TURN_BUDGETS', async () => {
    const testEnv = mergedEnv();
    const studentId = `rl-${crypto.randomUUID()}`;
    const analytics = createAnalyticsContext();
    const noteTurnSpy = vi.spyOn(analytics, 'noteTurnBudget');
    const ctx = createExecutionContext();
    await enforceRateLimit(testEnv, studentId, 'read', '/profile/get_profile', analytics, ctx);
    expect(noteTurnSpy).not.toHaveBeenCalled();
    await waitOnExecutionContext(ctx);
  });
});