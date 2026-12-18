/**
 * storage/profileScope.ts — Frappe is the scope authority for gallery (Contract §1.2).
 *
 * FIX (Cache API on workers.dev): previously used `caches.open()`, which throws
 * unconditionally on a bare *.workers.dev subdomain — this would crash every
 * /gallery request that needed to resolve profile scope. Replaced with the same
 * in-memory Map pattern used throughout cache/*.ts (see cache/idempotency.ts).
 *
 * v7 fix — null-safe scope normalization (unchanged from before): Frappe's
 * get_profile_scope can return state_id/district_id as a real `null`;
 * normalizeScopeValue accepts string | null | undefined and normalizes a missing
 * value to "" rather than crashing on `.trim()`.
 */

import { fetchFrappe } from "../frappe/client";
import { FRAPPE_METHODS } from "../frappe/mapRequest";
import type { ConfigSchema } from "../config/defaults";
import type { Env } from "../env";

export function normalizeScopeValue(v: string | null | undefined): string {
  return (v ?? "").trim().toLowerCase();
}

export interface ProfileScope {
  state: string;
  district: string;
  school: string;
  grade: number;
  assignmentId: string | null;
}

interface FrappeProfileScopeResult {
  state_id: string | null;
  district_id: string | null;
  school_id: string | null;
  grade: string | number;
  assignment_id?: string | null;
}

interface ScopeEntry {
  scope: ProfileScope;
  expiresAtMs: number;
}

const store = new Map<string, ScopeEntry>();

function sweepExpired(nowMs: number): void {
  if (store.size < 2000) return;
  for (const [key, entry] of store) {
    if (entry.expiresAtMs <= nowMs) store.delete(key);
  }
}

export async function getProfileScope(
  env: Env,
  cfg: Pick<ConfigSchema, "PROFILE_SCOPE_TTL_SECONDS">,
  studentId: string
): Promise<ProfileScope> {
  const nowMs = Date.now();
  const cached = store.get(studentId);
  if (cached && cached.expiresAtMs > nowMs) return cached.scope;

  const raw = await fetchFrappe<FrappeProfileScopeResult>(env, FRAPPE_METHODS.getProfileScope, {
    student_id: studentId,
  });

  const scope: ProfileScope = {
    state: normalizeScopeValue(raw.state_id),
    district: normalizeScopeValue(raw.district_id),
    school: normalizeScopeValue(raw.school_id),
    grade: Number(raw.grade),
    assignmentId: raw.assignment_id && raw.assignment_id.trim() ? raw.assignment_id.trim() : null,
  };

  sweepExpired(nowMs);
  store.set(studentId, { scope, expiresAtMs: nowMs + cfg.PROFILE_SCOPE_TTL_SECONDS * 1000 });

  return scope;
}