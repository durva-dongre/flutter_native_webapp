import { describe, it, expect, vi, afterEach } from 'vitest';
import { env } from 'cloudflare:test';
import { enforceRateLimit } from '../../src/util/rateLimit';
import * as turnBudgetModule from '../../src/cache/turnBudget';
import { createAnalyticsContext } from '../../src/router';
import { baseEnv } from '../support/fixtures';

afterEach(() => {
  vi.restoreAllMocks();
});

const testEnv = { ...baseEnv(), DB: env.DB };

describe('enforceRateLimit', () => {
  it('legacy call shape (no routePath/analytics) enforces burst only, never touches turn-budget', async () => {
    const spy = vi.spyOn(turnBudgetModule, 'checkAndIncrementTurn');
    const studentId = `rl-${crypto.randomUUID()}`;
    await expect(enforceRateLimit(testEnv, studentId, 'write')).resolves.toBeUndefined();
    expect(spy).not.toHaveBeenCalled();
  });

  it('throws rateLimited once burst is exceeded with no routePath', async () => {
    const studentId = `rl-${crypto.randomUUID()}`;
    for (let i = 0; i < 20; i++) {
      await enforceRateLimit(testEnv, studentId, 'write');
    }
    await expect(enforceRateLimit(testEnv, studentId, 'write')).rejects.toThrow(/rate limit exceeded for write/);
  });

  it('with routePath + analytics on a budgeted route: notes rate limit and turn budget, throws once exceeded', async () => {
    const studentId = `rl-${crypto.randomUUID()}`;
    const analytics = createAnalyticsContext();
    const noteRateSpy = vi.spyOn(analytics, 'noteRateLimit');
    const noteTurnSpy = vi.spyOn(analytics, 'noteTurnBudget');

    await enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', analytics);
    expect(noteRateSpy).toHaveBeenCalled();
    expect(noteTurnSpy).toHaveBeenCalledWith(1);

    await enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', analytics);
    expect(noteTurnSpy).toHaveBeenCalledWith(2);

    await expect(enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later', analytics)).rejects.toThrow(
      /turn budget exceeded for \/submission\/do_later/
    );
  });

  it('burst check runs before turn-budget check (short-circuits)', async () => {
    const studentId = `rl-${crypto.randomUUID()}`;
    for (let i = 0; i < 20; i++) {
      await enforceRateLimit(testEnv, studentId, 'write');
    }
    const spy = vi.spyOn(turnBudgetModule, 'checkAndIncrementTurn');
    await expect(enforceRateLimit(testEnv, studentId, 'write', '/submission/do_later')).rejects.toThrow();
    expect(spy).not.toHaveBeenCalled();
  });

  it('skips turn-budget logic entirely for a route not in TURN_BUDGETS', async () => {
    const studentId = `rl-${crypto.randomUUID()}`;
    const analytics = createAnalyticsContext();
    const noteTurnSpy = vi.spyOn(analytics, 'noteTurnBudget');
    await enforceRateLimit(testEnv, studentId, 'read', '/profile/get_profile', analytics);
    expect(noteTurnSpy).not.toHaveBeenCalled();
  });
});
