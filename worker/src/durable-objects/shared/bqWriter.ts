/**
 * durable-objects/shared/bqWriter.ts — tabledata.insertAll, a plain JSON REST endpoint
 * callable directly via fetch() with a cached OAuth2 bearer token.
 *
 * FIX (Cache API on workers.dev): the daily write-budget tracker previously used
 * `caches.open()`, which throws unconditionally on a bare *.workers.dev subdomain.
 * Even though BQ_ENABLED="false" currently short-circuits this file entirely in
 * this environment, fixing it here too prevents the exact same crash from
 * resurfacing the moment BQ is re-enabled on workers.dev. Replaced with the same
 * in-memory Map pattern used throughout cache/*.ts (see cache/idempotency.ts).
 * Durable Objects are isolate-scoped already, so this is a reasonable, best-effort
 * per-isolate budget — consistent with how this file already treated the cache
 * (eventually consistent, not exact).
 *
 * NOTE: there is no R2 dead-letter spill anymore. If the daily byte budget is exceeded,
 * or the insertAll call fails, this throws — the caller (StudentSession/ChatSession's
 * alarm handler) catches it, keeps the buffered rows in memory, and retries on the next
 * alarm (see bqFlushRetryDelayMs).
 *
 * BQ_ENABLED is a master kill switch, resolved from [vars] with no code change needed
 * to flip it. When "false" (or any value other than "true"/unset), bqInsertAll() returns
 * immediately with { inserted: 0 } — no OAuth token mint, no budget check, no fetch.
 */

import { resolveAnalyticsConfig, type AnalyticsConfigEnv } from "../../config/analytics";
import { getGoogleAccessTokenCached, parseServiceAccountJson } from "../../storage/gcsAuth";
import { utcDateString } from "../../util/time";

interface BqEnv extends AnalyticsConfigEnv {
  BQ_SERVICE_ACCOUNT_JSON: string;
  BQ_PROJECT_ID: string;
  BQ_DATASET: string;
  BQ_ENABLED?: string;
}

const BQ_INSERTALL_SCOPE = "https://www.googleapis.com/auth/bigquery.insertdata";
const BQ_API_BASE = "https://bigquery.googleapis.com/bigquery/v2";

function isBqEnabled(env: BqEnv): boolean {
  return env.BQ_ENABLED !== "false";
}

function buildInsertAllBody(rows: Record<string, unknown>[]): { body: string; byteLength: number } {
  const body = JSON.stringify({ ignoreUnknownValues: false, rows: rows.map((json) => ({ json })) });
  return { body, byteLength: body.length };
}

// In-memory daily write-budget tracker, keyed by UTC day string. Replaces the
// previous Cache-API-backed version (see module docblock).
interface BudgetEntry {
  usedBytes: number;
  expiresAtMs: number;
}
const budgetStore = new Map<string, BudgetEntry>();

function sweepExpiredBudget(nowMs: number): void {
  if (budgetStore.size < 10) return;
  for (const [key, entry] of budgetStore) {
    if (entry.expiresAtMs <= nowMs) budgetStore.delete(key);
  }
}

async function checkAndReserveWriteBudget(estimatedBytes: number, budget: number): Promise<boolean> {
  const nowMs = Date.now();
  const dayKey = utcDateString();

  sweepExpiredBudget(nowMs);

  const existing = budgetStore.get(dayKey);
  const usedBytes = existing && existing.expiresAtMs > nowMs ? existing.usedBytes : 0;
  if (usedBytes + estimatedBytes > budget) return false;

  budgetStore.set(dayKey, { usedBytes: usedBytes + estimatedBytes, expiresAtMs: nowMs + 86400 * 1000 });
  return true;
}

async function refundWriteBudget(estimatedBytes: number): Promise<void> {
  const nowMs = Date.now();
  const dayKey = utcDateString();
  const existing = budgetStore.get(dayKey);
  const usedBytes = existing && existing.expiresAtMs > nowMs ? existing.usedBytes : 0;
  const refunded = Math.max(0, usedBytes - estimatedBytes);
  budgetStore.set(dayKey, { usedBytes: refunded, expiresAtMs: nowMs + 86400 * 1000 });
}

interface InsertAllRowError {
  index: number;
  errors: Array<{ reason: string; message: string }>;
}

async function bqInsertAllCall(env: BqEnv, table: string, body: string, writeTimeoutMs: number): Promise<void> {
  const sa = parseServiceAccountJson(env.BQ_SERVICE_ACCOUNT_JSON);
  const token = await getGoogleAccessTokenCached(sa, BQ_INSERTALL_SCOPE);

  const url = `${BQ_API_BASE}/projects/${env.BQ_PROJECT_ID}/datasets/${env.BQ_DATASET}/tables/${table}/insertAll`;

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), writeTimeoutMs);
  try {
    const res = await fetch(url, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body,
      signal: controller.signal,
    });

    if (!res.ok) {
      const text = await res.text().catch(() => "");
      throw new Error(`BQ insertAll to ${table} failed: ${res.status} ${text.slice(0, 500)}`);
    }

    const resultBody = (await res.json().catch(() => ({}))) as { insertErrors?: InsertAllRowError[] };
    if (resultBody.insertErrors && resultBody.insertErrors.length > 0) {
      throw new Error(
        `BQ insertAll to ${table} returned ${resultBody.insertErrors.length} row-level error(s): ${JSON.stringify(
          resultBody.insertErrors
        ).slice(0, 500)}`
      );
    }
  } finally {
    clearTimeout(timer);
  }
}

export async function bqInsertAll(env: BqEnv, table: string, rows: Record<string, unknown>[]): Promise<{ inserted: number }> {
  if (rows.length === 0) return { inserted: 0 };

  if (!isBqEnabled(env)) {
    return { inserted: 0 };
  }

  const cfg = resolveAnalyticsConfig(env);

  const { body, byteLength: estimatedBytes } = buildInsertAllBody(rows);
  const budgetOk = await checkAndReserveWriteBudget(estimatedBytes, cfg.bqDailyByteBudget);
  if (!budgetOk) {
    throw new Error(`BQ daily write budget exhausted — insert to ${table} (${estimatedBytes} bytes) was not sent`);
  }

  try {
    await bqInsertAllCall(env, table, body, cfg.bqWriteTimeoutMs);
    return { inserted: rows.length };
  } catch (err) {
    await refundWriteBudget(estimatedBytes);
    throw err;
  }
}