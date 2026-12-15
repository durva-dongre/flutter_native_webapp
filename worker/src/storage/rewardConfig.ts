/**
 * storage/rewardConfig.ts — cached read of Frappe's Shared-Settings-backed reward
 * numbers and caps (Contract §0.1 / §0.3), for exposure on GET /app/config.
 *
 * Mirrors storage/profileScope.ts's caching pattern exactly: an in-memory Map,
 * isolate-scoped, refreshed at most once per REWARD_CONFIG_TTL_SECONDS. This is a
 * deliberate, separate cache from profileScope's — keyed globally (there is one
 * reward config for the whole deployment, not one per student) rather than per
 * studentId.
 *
 * Per Contract §0.3 ("Singleton-default gap"), every one of these fields has a safe,
 * documented hardcoded fallback that mirrors Frappe's own doctype-JSON default
 * exactly. If the Frappe call fails outright (network error, Frappe down), this
 * module falls back to those same hardcoded defaults rather than failing the whole
 * /app/config response — reward numbers displayed in the app are advisory/display
 * values here, never used by the Worker to compute or enforce anything itself (no
 * reward computation or cap enforcement lives in the Worker — Contract §14).
 *
 * This is read-only, display-oriented config. It must never be used to enforce a cap
 * or compute a reward Worker-side — that stays exclusively Frappe's job, reported
 * back as-is on each write/sync response (submit_video_watched, submit_quiz,
 * submit_artwork, /progress/sync, /progress/last_submission).
 */

import { fetchFrappe } from "../frappe/client";
import { FRAPPE_METHODS } from "../frappe/mapRequest";
import type { Env } from "../env";

export interface RewardConfig {
  points_video_complete: number;
  points_per_correct_answer: number;
  points_submission_first_attempt: number;
  points_submission_review_valid: number;
  gems_submission_review_valid: number;
  max_submission_attempts: number;
  max_submissions_per_week: number;
}

/** Mirrors the doctype JSON's own stated defaults exactly — Contract §0.1's
 *  "Fallback default" column. Used both as Frappe-side defense-in-depth (the
 *  "Singleton-default gap") and here, Worker-side, if the Frappe call itself fails. */
export const DEFAULT_REWARD_CONFIG: RewardConfig = {
  points_video_complete: 10,
  points_per_correct_answer: 1,
  points_submission_first_attempt: 25,
  points_submission_review_valid: 10,
  gems_submission_review_valid: 1,
  max_submission_attempts: 2,
  max_submissions_per_week: 1000,
};

const REWARD_CONFIG_TTL_SECONDS = 300; // same cadence as CONFIG_REFRESH_SECONDS
const GLOBAL_CACHE_KEY = "reward_config";

interface RewardConfigEntry {
  config: RewardConfig;
  expiresAtMs: number;
}

const store = new Map<string, RewardConfigEntry>();

function isPositiveFiniteNumber(v: unknown): v is number {
  return typeof v === "number" && Number.isFinite(v) && v > 0;
}

/** Defends the same way every Frappe-side reward accessor already does (Contract
 *  §0.3): a missing/non-numeric/non-positive field falls back to its own documented
 *  default individually, rather than discarding the whole response over one bad
 *  field. */
function coerceRewardConfig(raw: Partial<Record<keyof RewardConfig, unknown>>): RewardConfig {
  const out = { ...DEFAULT_REWARD_CONFIG };
  for (const key of Object.keys(DEFAULT_REWARD_CONFIG) as Array<keyof RewardConfig>) {
    const value = raw[key];
    if (isPositiveFiniteNumber(value)) {
      out[key] = value;
    }
  }
  return out;
}

/**
 * Returns the current reward/cap config, refreshing from Frappe at most once per
 * REWARD_CONFIG_TTL_SECONDS per isolate. On any Frappe-call failure (network error,
 * Frappe down, unexpected shape), logs and falls back to DEFAULT_REWARD_CONFIG rather
 * than throwing — a slow/unavailable Shared Settings read must never break
 * GET /app/config, since the rest of that response (tiers, gallery limits, upload
 * caps, submission/video/quiz structural info) has nothing to do with Frappe at all.
 */
export async function getRewardConfig(env: Env): Promise<RewardConfig> {
  const nowMs = Date.now();
  const cached = store.get(GLOBAL_CACHE_KEY);
  if (cached && cached.expiresAtMs > nowMs) return cached.config;

  try {
    const raw = await fetchFrappe<Partial<Record<keyof RewardConfig, unknown>>>(
      env,
      FRAPPE_METHODS.getRewardConfig,
      {}
    );
    const resolved = coerceRewardConfig(raw);
    store.set(GLOBAL_CACHE_KEY, { config: resolved, expiresAtMs: nowMs + REWARD_CONFIG_TTL_SECONDS * 1000 });
    return resolved;
  } catch (err) {
    console.error("[rewardConfig] Frappe call failed, falling back to hardcoded defaults", err);
    // Cache the fallback too, briefly, so a sustained Frappe outage doesn't cause a
    // fresh failed call on every single /app/config request — same spirit as
    // config/index.ts's own refreshFromD1 "keep previous layer on failure" behavior,
    // except there is no previous successful layer yet, so we fall back to defaults.
    store.set(GLOBAL_CACHE_KEY, { config: DEFAULT_REWARD_CONFIG, expiresAtMs: nowMs + REWARD_CONFIG_TTL_SECONDS * 1000 });
    return DEFAULT_REWARD_CONFIG;
  }
}