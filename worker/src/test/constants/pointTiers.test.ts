import { describe, it, expect } from 'vitest';
import { tierInfo } from '../../src/constants/pointTiers';

describe('tierInfo with default tiers', () => {
  it.each([
    [0, 'bronze'],
    [99, 'bronze'],
    [100, 'silver'],
    [199, 'silver'],
    [200, 'gold'],
    [299, 'gold'],
    [300, 'platinum'],
    [999999, 'platinum'],
    [-5, 'bronze'],
  ])('tierInfo(%i) -> %s', (points, expected) => {
    expect(tierInfo(points).points_tier).toBe(expected);
  });
});

describe('tierInfo with custom tiers', () => {
  it('returns the single tier for a single-tier array', () => {
    expect(tierInfo(150, [{ id: 'only', min: 0 }]).points_tier).toBe('only');
  });

  it('picks the correct tier among custom tiers', () => {
    expect(
      tierInfo(50, [
        { id: 'a', min: 0 },
        { id: 'b', min: 1000 },
      ]).points_tier
    ).toBe('a');
  });
});
