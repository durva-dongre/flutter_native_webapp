/**
 * storage/languageConfig.ts — cached read of Frappe's TAP Language rows, for
 * exposure on GET /app/config (or its own dedicated endpoint). Mirrors
 * storage/rewardConfig.ts's caching pattern exactly: an in-memory Map,
 * isolate-scoped, refreshed at most once per LANGUAGE_CONFIG_TTL_SECONDS.
 * This is a deliberate, separate cache from rewardConfig's own — keyed
 * globally (there is one language list for the whole deployment, not one
 * per student), same as reward config.
 *
 * This is read-only, display/picker-oriented config. The Worker caches it
 * so the app's language picker never pays a live Frappe round trip on
 * every load, and so a transient Frappe outage degrades to "serve the
 * last known list" rather than failing the whole /app/config response.
 */

import { fetchFrappe } from "../frappe/client";
import { FRAPPE_METHODS } from "../frappe/mapRequest";
import type { Env } from "../env";

export interface LanguageEntry {
  code: string;
  name: string;
}

export interface LanguageConfig {
  by_code: Record<string, string>;
  languages: LanguageEntry[];
}

/** Empty fallback used only if Frappe has never been reached successfully at
 *  all (first isolate load, Frappe down) — an empty picker is a visibly
 *  degraded but non-crashing state, consistent with how rewardConfig.ts
 *  falls back to DEFAULT_REWARD_CONFIG rather than throwing. */
export const EMPTY_LANGUAGE_CONFIG: LanguageConfig = { by_code: {}, languages: [] };

const LANGUAGE_CONFIG_TTL_SECONDS = 300; // same cadence as CONFIG_REFRESH_SECONDS / reward config
const GLOBAL_CACHE_KEY = "language_config";

interface LanguageConfigEntry {
  config: LanguageConfig;
  expiresAtMs: number;
}

const store = new Map<string, LanguageConfigEntry>();

function isLanguageEntry(v: unknown): v is LanguageEntry {
  if (!v || typeof v !== "object") return false;
  const r = v as Record<string, unknown>;
  return typeof r.code === "string" && typeof r.name === "string";
}

function coerceLanguageConfig(raw: unknown): LanguageConfig {
  if (!raw || typeof raw !== "object") return EMPTY_LANGUAGE_CONFIG;
  const r = raw as Record<string, unknown>;

  const languages = Array.isArray(r.languages) ? r.languages.filter(isLanguageEntry) : [];

  const by_code: Record<string, string> =
    r.by_code && typeof r.by_code === "object"
      ? Object.fromEntries(
          Object.entries(r.by_code as Record<string, unknown>).filter(
            (entry): entry is [string, string] => typeof entry[1] === "string"
          )
        )
      : Object.fromEntries(languages.map((l) => [l.code, l.name]));

  return { by_code, languages };
}

/**
 * Returns the current language list, refreshing from Frappe at most once per
 * LANGUAGE_CONFIG_TTL_SECONDS per isolate. On any Frappe-call failure, logs
 * and falls back to the last successfully cached config if one exists, or
 * EMPTY_LANGUAGE_CONFIG on a first-ever failure — never throws, since a
 * slow/unavailable Frappe read must not break GET /app/config.
 */
export async function getLanguageConfig(env: Env): Promise<LanguageConfig> {
  const nowMs = Date.now();
  const cached = store.get(GLOBAL_CACHE_KEY);
  if (cached && cached.expiresAtMs > nowMs) return cached.config;

  try {
    const raw = await fetchFrappe<unknown>(env, FRAPPE_METHODS.getLanguages, {});
    const resolved = coerceLanguageConfig(raw);
    store.set(GLOBAL_CACHE_KEY, { config: resolved, expiresAtMs: nowMs + LANGUAGE_CONFIG_TTL_SECONDS * 1000 });
    return resolved;
  } catch (err) {
    console.error("[languageConfig] Frappe call failed, falling back", err);
    // Keep serving the last known-good config, if any, rather than wiping it
    // out on a single transient failure — same spirit as rewardConfig.ts's
    // own "keep previous layer on failure" behavior, except here we prefer
    // the STALE cached value (if one exists) over the empty fallback.
    const fallback = cached?.config ?? EMPTY_LANGUAGE_CONFIG;
    store.set(GLOBAL_CACHE_KEY, { config: fallback, expiresAtMs: nowMs + LANGUAGE_CONFIG_TTL_SECONDS * 1000 });
    return fallback;
  }
}