import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';

function walk(dir: string): string[] {
  const out: string[] = [];
  for (const entry of readdirSync(dir)) {
    const full = join(dir, entry);
    const stats = statSync(full);
    if (stats.isDirectory()) {
      out.push(...walk(full));
    } else if (entry.endsWith('.ts')) {
      out.push(full);
    }
  }
  return out;
}

describe('documents known caches.open() incompatibility', () => {
  it('caches.open( appears only in cache/rateLimitCache.ts, cache/turnBudget.ts, and durable-objects/shared/bqWriter.ts\'s own docblock mentions of it', () => {
    const cacheDir = join(__dirname, '..', 'cache');
    const files = walk(cacheDir);
    const offenders: string[] = [];
    for (const file of files) {
      const content = readFileSync(file, 'utf-8');
      const base = file.split('/').pop() as string;
      const isAllowed = base === 'rateLimitCache.ts' || base === 'turnBudget.ts';
      if (content.includes('caches.open(') && !isAllowed) {
        offenders.push(base);
      }
    }
    expect(offenders).toEqual([]);
  });
});
