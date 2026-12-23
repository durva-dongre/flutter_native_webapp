/**
 * env.ts
 *
 * FIX (bug #14 / #23): SubmissionType is no longer redeclared here — it is imported
 * from storage/keys.ts, which is now the single source of truth. Previously this file
 * and storage/keys.ts each declared an independent `type SubmissionType = "image" |
 * "video"` — structurally identical today, but nothing would have caught them
 * drifting apart if one were extended (e.g. adding "audio") without the other.
 *
 * AppError now carries an optional `subCode` -- Frappe's own error_code, preserved as
 * a distinguishable sub-code instead of being discarded or jammed into the `message`
 * field. `forbidden` (403) is its own error factory/code, separate from `unauthorized`
 * (401) -- both are real, permanent, non-retryable failures and must never be mapped
 * to a "safe to retry" code (see frappe/client.ts).
 *
 * NEW (school-login flow): SCHOOL_TOKEN_SECRET, the signing secret for the "school"
 * token kind (auth/sessionToken.ts) — a short-TTL, pre-confirm bearer credential
 * minted by handlers/schoolHandlers.ts::resolve and verified by every other
 * /auth/school/* route via auth/middleware.ts::requireSchoolToken. Deliberately a
 * separate secret from STUDENT_TOKEN_SECRET and PHONE_TOKEN_SECRET — the same
 * reasoning that already applies to keeping those two apart: a leak of one secret
 * must never let an attacker forge a token of a different kind. SCHOOL_TOKEN_TTL_SECONDS
 * is this token's configured lifetime, read the same way STUDENT_TOKEN_TTL_SECONDS /
 * PHONE_TOKEN_TTL_SECONDS already are (optional on Env; config/defaults.ts supplies
 * the fallback).
 *
 * NEW (TTS): text-to-speech via Gnani/Vachana, cached in R2. NOTE — the TTS R2
 * bucket, like R2_SUBMISSIONS_BUCKET_NAME above it, lives on an EXTERNAL Cloudflare
 * account (not the account this Worker is deployed to), so it is NOT a
 * `[[r2_buckets]]` binding (R2Bucket) — bindings only resolve buckets on the Worker's
 * own account. Instead, storage/tts.ts talks to it over R2's S3-compatible REST API,
 * signed with SigV4, the exact same approach storage/r2.ts already uses for
 * R2_SUBMISSIONS_BUCKET_NAME. That means TTS needs the same three-part shape
 * R2_SUBMISSIONS_BUCKET_NAME/R2_ACCOUNT_ID/R2_ACCESS_KEY_ID+R2_SECRET_ACCESS_KEY
 * already has, just under its own TTS_-prefixed names:
 *   - TTS_AUDIO_BUCKET_NAME, TTS_R2_ACCOUNT_ID — plain [vars] (not sensitive on
 *     their own, same as R2_SUBMISSIONS_BUCKET_NAME/R2_ACCOUNT_ID already aren't).
 *   - TTS_R2_ACCESS_KEY_ID, TTS_R2_SECRET_ACCESS_KEY — SECRETS. These may be set to
 *     the exact same values as R2_ACCESS_KEY_ID/R2_SECRET_ACCESS_KEY if the TTS
 *     bucket lives under the same R2 API token as submissions, or to a distinct pair
 *     if it should be scoped separately (recommended if the TTS bucket lives on a
 *     third, different external account than submissions does).
 *   - GNANI_API_KEY — SECRET, Gnani/Vachana's X-API-Key-ID credential.
 *   - GNANI_TTS_BASE_URL, TTS_MODEL, TTS_DEFAULT_VOICE — plain [vars]; deploy-time,
 *     per-environment constants (which endpoint/model/voice to call), not a runtime
 *     business knob — see storage/tts.ts's own module docblock for the full
 *     reasoning on why these are vars rather than D1-overridable ConfigSchema
 *     fields.
 */

import type { SubmissionType } from "./storage/keys";
export type { SubmissionType };

export interface Env {
  DB: D1Database;

  R2_ACCESS_KEY_ID: string;
  R2_SECRET_ACCESS_KEY: string;
  R2_ACCOUNT_ID: string;
  R2_SUBMISSIONS_BUCKET_NAME: string;

  // ── Text-to-speech (Gnani/Vachana), R2-cached on an external account ──
  // See module docblock "NEW (TTS)" above for the full reasoning on why this is a
  // signed-REST-call setup (storage/tts.ts) rather than a `[[r2_buckets]]` binding.

  /** SECRET — Gnani/Vachana's X-API-Key-ID credential. `wrangler secret put
   *  GNANI_API_KEY`. Never a [vars] entry, never D1-overridable. */
  GNANI_API_KEY: string;
  /** Plain var — Gnani's TTS REST endpoint, e.g.
   *  "https://api.vachana.ai/api/v1/tts/inference". */
  GNANI_TTS_BASE_URL: string;
  /** Plain var — which Timbre model to synthesize with (e.g. "timbre-v3.0").
   *  Configurable per-environment in wrangler.toml [vars] without a code change. */
  TTS_MODEL: string;
  /** Plain var — voice used when the caller doesn't specify one (e.g. "Lakshmi").
   *  Configurable per-environment in wrangler.toml [vars] without a code change. */
  TTS_DEFAULT_VOICE: string;

  /** Plain var — name of the R2 bucket TTS clips are cached in. Lives on an
   *  EXTERNAL Cloudflare account (same situation as R2_SUBMISSIONS_BUCKET_NAME) —
   *  reached via signed REST calls, never a binding. */
  TTS_AUDIO_BUCKET_NAME: string;
  /** Plain var — the Cloudflare account ID that OWNS the TTS R2 bucket (NOT this
   *  Worker's own account, and not necessarily the same as R2_ACCOUNT_ID either,
   *  though it may be if both buckets live on the same external account). */
  TTS_R2_ACCOUNT_ID: string;
  /** SECRET — R2 API token access key id with read+write access to the TTS bucket.
   *  May be set to the same value as R2_ACCESS_KEY_ID if reusing the submissions
   *  bucket's token, or a distinct one scoped only to the TTS bucket. */
  TTS_R2_ACCESS_KEY_ID: string;
  /** SECRET — paired with TTS_R2_ACCESS_KEY_ID above. */
  TTS_R2_SECRET_ACCESS_KEY: string;

  MAGIC_LINK_SECRET: string;
  PHONE_TOKEN_SECRET: string;
  STUDENT_TOKEN_SECRET: string;
  /** NEW — signing secret for the school-login flow's pre-confirm "school" token
   *  kind (auth/sessionToken.ts). Independent from every other token secret. */
  SCHOOL_TOKEN_SECRET: string;
  GALLERY_SCOPE_TOKEN_SECRET: string;
  INTERNAL_API_SECRET: string;

  FRAPPE_BASE_URL: string;
  FRAPPE_API_KEY: string;
  FRAPPE_API_SECRET: string;

  GCS_SERVICE_ACCOUNT_JSON: string;
  GCS_AUTHENTICATED_BUCKET: string;

  AI_PROVIDER_API_KEY: string;
  AI_PROVIDER_BASE_URL: string;
  AI_PROVIDER_MODEL: string;

  BQ_SERVICE_ACCOUNT_JSON: string;
  BQ_PROJECT_ID: string;
  BQ_DATASET: string;
  BQ_ENABLED?: string;

  GALLERY_FALLBACK_ENABLED?: string;
  GALLERY_FALLBACK_CASCADE?: string;
  GALLERY_SORT?: string;
  GALLERY_PAGE_DEFAULT?: string;
  GALLERY_PAGE_MAX?: string;
  GALLERY_PAGE_CACHE_SECONDS?: string;
  GALLERY_ROW_CACHE_SECONDS?: string;
  GALLERY_SHOW_NAMES?: string;
  PRESIGN_WINDOW_SECONDS?: string;
  PRESIGN_EXPIRY_SECONDS?: string;
  UPLOAD_MAX_BYTES_IMAGE?: string;
  UPLOAD_MAX_BYTES_VIDEO?: string;
  UPLOAD_URL_EXPIRY_SECONDS?: string;
  PROFILE_SCOPE_TTL_SECONDS?: string;
  CONFIG_REFRESH_SECONDS?: string;
  ID_RANDOM_CHARS?: string;
  POINT_TIERS_VERSION?: string;

  DEFAULT_SUBMISSION_CONTEXT?: string;

  STUDENT_TOKEN_TTL_SECONDS?: string;
  PHONE_TOKEN_TTL_SECONDS?: string;
  /** NEW — fallback-overridable TTL (seconds) for the school-login flow's
   *  pre-confirm "school" token. See config/defaults.ts for the documented
   *  default (900s / 15 min, mirroring Frappe's own Shared Settings field). */
  SCHOOL_TOKEN_TTL_SECONDS?: string;

  // TTS runtime knobs — D1-overridable via config/index.ts (see config/defaults.ts).
  // TTS_MODEL / TTS_DEFAULT_VOICE / TTS_AUDIO_BUCKET_NAME / TTS_R2_ACCOUNT_ID are
  // intentionally NOT here: they're required, non-optional fields above (vars),
  // not D1-overridable ConfigSchema fields.
  TTS_SAMPLE_RATE?: string;
  TTS_BITRATE?: string;
  TTS_ALLOWED_LANGUAGES?: string;
  TTS_MAX_TEXT_CHARS?: string;

  SESSION_IDLE_TIMEOUT_MS?: string;
  SESSION_MAX_LIFETIME_MS?: string;
  CHAT_IDLE_TIMEOUT_MS?: string;
  CHAT_MAX_HISTORY_TURNS?: string;
  CHAT_MAX_EXCHANGES_PER_SESSION?: string;
  CHAT_MAX_EXCHANGES_PER_STUDENT_PER_DAY?: string;
  CHAT_MAX_CONTEXT_BYTES?: string;
  BQ_FLUSH_RETRY_DELAY_MS?: string;
  BQ_MAX_FLUSH_RETRIES?: string;
  BQ_DAILY_BYTE_BUDGET?: string;
  MAX_TAPS_PER_ROW?: string;
  BQ_WRITE_TIMEOUT_MS?: string;

  ENVIRONMENT: "staging" | "production";

  STUDENT_SESSION: DurableObjectNamespace;
  CHAT_SESSION: DurableObjectNamespace;

  REQUEST_ANALYTICS: AnalyticsEngineDataset;
}

export type RouteClass = "write" | "read" | "chat" | "telemetry" | "auth";
export type ActivityContext = "program" | "event";

export type ErrorCode =
  | "UNAUTHORIZED"
  | "FORBIDDEN"
  | "STUDENT_NOT_FOUND"
  | "INVALID_INPUT"
  | "NOT_FOUND"
  | "NOT_READY"
  | "UPSTREAM_ERROR"
  | "RATE_LIMITED"
  | "CONFLICT"
  | "SERVER_ERROR"
  | "upload_not_confirmed"
  | "upload_size_invalid"
  | "upload_type_mismatch";

export class AppError extends Error {
  readonly code: ErrorCode;
  readonly httpStatus: number;
  /** Frappe's own error_code, when this AppError was built from a Frappe response.
   *  Lets a client distinguish "course_completed" from "weekly_cap_reached" from a
   *  message-derived slug, without parsing `message` as if it were a machine code. */
  readonly subCode?: string;
  constructor(code: ErrorCode, message: string, httpStatus = 400, subCode?: string) {
    super(message);
    this.code = code;
    this.httpStatus = httpStatus;
    this.subCode = subCode;
  }
}

export const unauthorized = (msg = "Unauthorized", subCode?: string) => new AppError("UNAUTHORIZED", msg, 401, subCode);
export const forbidden = (msg = "Forbidden", subCode?: string) => new AppError("FORBIDDEN", msg, 403, subCode);
export const studentNotFound = (msg = "Student not found", subCode?: string) =>
  new AppError("STUDENT_NOT_FOUND", msg, 404, subCode);
export const invalidInput = (msg: string, subCode?: string) => new AppError("INVALID_INPUT", msg, 400, subCode);
export const notFound = (msg: string, subCode?: string) => new AppError("NOT_FOUND", msg, 404, subCode);
export const notReady = (msg = "Not ready yet") => new AppError("NOT_READY", msg, 409);
export const upstreamError = (msg: string) => new AppError("UPSTREAM_ERROR", msg, 502);
export const rateLimited = (msg = "Rate limit exceeded") => new AppError("RATE_LIMITED", msg, 429);
export const conflict = (msg: string, subCode?: string) => new AppError("CONFLICT", msg, 409, subCode);
export const serverError = (msg = "Internal server error") => new AppError("SERVER_ERROR", msg, 500);

export const uploadNotConfirmed = (msg = "Upload not confirmed on storage") =>
  new AppError("upload_not_confirmed", msg, 400);
export const uploadSizeInvalid = (msg = "Uploaded file size is out of bounds") =>
  new AppError("upload_size_invalid", msg, 400);
export const uploadTypeMismatch = (msg = "Uploaded file content type does not match") =>
  new AppError("upload_type_mismatch", msg, 400);

export const VALID_ACTIVITY_CONTEXTS: readonly ActivityContext[] = ["program", "event"] as const;

export function parseActivityContext(raw: unknown, fallback: ActivityContext): ActivityContext {
  if (raw === undefined || raw === null || raw === "") return fallback;
  if (raw === "program" || raw === "event") return raw;
  throw invalidInput('context must be "program" or "event"');
}

/**
 * Shape of the optional `_t` telemetry batch any authenticated request body may carry
 * (see telemetry/collector.ts). Declared here, once, so every handler and the router's
 * own uniform piggyback step (router.ts::extractAndForwardTelemetry) agree on the
 * exact shape rather than each handler inlining its own `{_t?: unknown}` body type.
 */
export interface TelemetryCarryingBody {
  _t?: unknown;
}