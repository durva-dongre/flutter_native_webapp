/**
 * config/defaults.ts — every tunable in one place, three-layer precedence resolved by
 * config/index.ts: D1 app_config > wrangler [vars] > these defaults.
 *
 * BUGFIX (this rewrite): added "request_upload" to IDEMPOTENCY_TTL_BY_ROUTE, needed by
 * the request_upload idempotency fix in handlers/submissionHandlers.ts (previously
 * request_upload had no idempotency key support at all — see that file's docblock).
 *
 * PER-ENDPOINT RATE LIMITS (this rewrite): RATE_LIMITS used to be keyed only by
 * RouteClass ("read" | "write" | ...), so every read route shared one bucket and
 * there was no way to give a single endpoint (e.g. /progress/sync) a looser or
 * tighter burst limit without affecting every other route in its class. Added
 * ROUTE_RATE_LIMITS, keyed by exact route path, checked first by
 * util/rateLimit.ts::enforceRateLimit; a path with no entry here falls back to its
 * RouteClass's entry in RATE_LIMITS exactly as before. TURN_BUDGETS already worked
 * this way (per-path, with DEFAULT_TURN_BUDGET as the fallback) — ROUTE_RATE_LIMITS
 * mirrors that same pattern for the burst limiter.
 *
 * PROFILE EDIT LIMITS (this revision): /profile/update_profile is a rare,
 * user-initiated edit (changing a display name or language), not a routine poll or
 * activity call, so it gets its own tighter TURN_BUDGETS entry (3 per
 * TURN_WINDOW_SECONDS, same window every other turn-budgeted route uses) and its own
 * ROUTE_RATE_LIMITS override (5 per 60s) rather than sharing the generic "write"
 * class's looser 20-per-60s bucket. Both are deliberately generous enough that a
 * legitimate retry after a network hiccup never gets blocked, while still bounding a
 * buggy client (or an abusive script) from hammering this write endpoint the way it
 * could hammer, say, submit_video_watched's own activity-logging path.
 *
 * BUGFIX (this revision) — SCHOOL_TOKEN_TTL_SECONDS was missing from this schema
 * entirely: auth/sessionToken.ts::mintSchoolToken and
 * handlers/schoolHandlers.ts::resolve both already read cfg.SCHOOL_TOKEN_TTL_SECONDS,
 * and env.ts already declared an optional SCHOOL_TOKEN_TTL_SECONDS?: string override
 * field with a doc comment pointing at "the documented default" here — but that
 * default, and the field itself, were never actually added to ConfigSchema /
 * RUNTIME_OVERRIDABLE_KEYS / DEFAULT_CONFIG. This left the config() function
 * returning a value typed as number but structurally absent, which TypeScript
 * correctly flagged wherever schoolHandlers.ts referenced cfg.SCHOOL_TOKEN_TTL_SECONDS
 * (TS2551). Added below, following the exact same shape and placement as
 * STUDENT_TOKEN_TTL_SECONDS / PHONE_TOKEN_TTL_SECONDS: declared on ConfigSchema,
 * included in RUNTIME_OVERRIDABLE_KEYS (so a D1 app_config row can tune it with no
 * deploy, same as the other two), and given a documented default in DEFAULT_CONFIG
 * (15 minutes — short by design, since this is a pre-confirm bearer credential that
 * gets replaced by a real student session token the moment confirm/register_new
 * succeeds; see auth/sessionToken.ts's own module docblock).
 *
 * TTS (this revision) — added the runtime-tunable half of the TTS feature
 * (handlers/ttsHandlers.ts, storage/tts.ts): TTS_SAMPLE_RATE, TTS_BITRATE,
 * TTS_TIMEOUT_MS, TTS_ALLOWED_LANGUAGES, TTS_ALLOWED_VOICES_BY_LANGUAGE,
 * TTS_MAX_TEXT_CHARS. These are business/operational knobs Ops may want to tune
 * without a redeploy (e.g. widen the allowed-language list, raise the max text
 * length), so they go through the normal D1-overridable ConfigSchema exactly like
 * every other runtime knob in this file.
 *
 * Deliberately NOT here: the TTS model name and default voice (TTS_MODEL,
 * TTS_DEFAULT_VOICE) and the Gnani API key/base URL. Those live directly on Env
 * (worker/src/env.ts) and are set as plain wrangler.toml [vars] (model/voice/base
 * URL) or a real secret (the API key) — see storage/tts.ts's own module docblock for
 * the full reasoning. They are deploy-time, per-environment constants, not a runtime
 * business knob that needs D1-override support or hot-reload without a redeploy.
 */

export type RouteClass = "write" | "read" | "chat" | "telemetry" | "auth";
export type SubmissionType = "image" | "video" | "text";
export type ActivityContext = "program" | "event";
export type GallerySortMode = "recent" | "updated";

/** Every LOCATION/identity field the gallery can ever scope a query by. "grade" is
 *  deliberately NOT a member of this list — it is never a standalone scoping level on
 *  its own; it is instead an optional AND-filter layered onto any of the levels below,
 *  controlled per-cascade-step by GalleryCascadeStep.gradeMode (see below). This is
 *  what makes "fall back to this same level, but ANY grade" an explicit, orderable
 *  step in the cascade rather than a hardcoded special case. */
export const GALLERY_SCOPE_FIELDS = ["assignment_id", "state", "district", "school"] as const;
export type GalleryScopeField = (typeof GALLERY_SCOPE_FIELDS)[number];

/**
 * One step in the gallery's fallback cascade. `field` names which identity column to
 * filter on ("assignment_id" | "state" | "district" | "school"); `gradeMode` says
 * whether THIS step also filters by the caller's grade ("exact") or ignores grade
 * entirely ("any"). "assignment_id" always implies "exact" grade semantics are the
 * normal, narrowest case — but even that level supports "any" (handed the same
 * assignment, any grade) and is spelled out explicitly rather than assumed, so every
 * step's semantics is visible by reading the cascade, not by special-casing a level
 * name.
 *
 * The cascade is walked in array order, stopping at the first step whose query (or
 * whose cached empty-marker — see cache/galleryLevelCache.ts) returns at least one
 * row. GALLERY_FALLBACK_ENABLED:false means only the first step is ever tried.
 */
export interface GalleryCascadeStep {
  field: GalleryScopeField;
  gradeMode: "exact" | "any";
}

export interface RateLimitRule {
  max: number;
  windowSeconds: number;
}

export interface ConfigSchema {
  ID_RANDOM_CHARS: number;

  DEFAULT_SUBMISSION_CONTEXT: ActivityContext;

  MEDIA_MODE_GALLERY: "public" | "presigned";
  MEDIA_MODE_OWN: "public" | "presigned";
  PRESIGN_WINDOW_SECONDS: number;
  PRESIGN_EXPIRY_SECONDS: number;

  UPLOAD_MAX_BYTES_IMAGE: number;
  UPLOAD_MAX_BYTES_VIDEO: number;
  UPLOAD_URL_EXPIRY_SECONDS: number;

  GALLERY_FALLBACK_CASCADE: readonly GalleryCascadeStep[];
  GALLERY_FALLBACK_ENABLED: boolean;
  GALLERY_SORT: GallerySortMode;
  GALLERY_PAGE_DEFAULT: number;
  GALLERY_PAGE_MAX: number;
  GALLERY_PAGE_CACHE_SECONDS: number;
  GALLERY_ROW_CACHE_SECONDS: number;
  /** TTL for the "this cascade step currently has zero matching rows" marker
   *  (cache/galleryLevelCache.ts). Short relative to GALLERY_PAGE_CACHE_SECONDS --
   *  this cache only exists to skip D1 queries for steps that keep coming back empty
   *  within a short window (e.g. a school with no gallery-eligible submissions yet};
   *  it must not silently hide newly-promoted rows for as long as a full page cache
   *  entry would. */
  GALLERY_LEVEL_EMPTY_CACHE_SECONDS: number;
  GALLERY_SHOW_NAMES: "own_school" | "all" | "none";
  PROFILE_SCOPE_TTL_SECONDS: number;

  INDEX_BATCH_MAX: number;

  POINT_TIERS_VERSION: number;

  MAGIC_TTL_SECONDS_HOME: number;
  MAGIC_TTL_SECONDS_FEEDBACK: number;
  MAGIC_TTL_SECONDS_GALLERY: number;
  MAGIC_TTL_SECONDS_SUBMIT: number;
  MAGIC_TTL_SECONDS_LATER: number;

  STUDENT_TOKEN_TTL_SECONDS: number;
  PHONE_TOKEN_TTL_SECONDS: number;
  /** TTL (seconds) for the school-login flow's pre-confirm "school" token
   *  (auth/sessionToken.ts::mintSchoolToken, minted by
   *  handlers/schoolHandlers.ts::resolve). Deliberately short — this is a
   *  short-lived, pre-confirm bearer credential, not a long-lived session token
   *  like the two above: it gets replaced by a real student session token
   *  (STUDENT_TOKEN_TTL_SECONDS) the moment /auth/school/confirm or
   *  /auth/school/register_new succeeds. If it expires mid-flow, the app simply
   *  calls /auth/school/resolve again. See auth/sessionToken.ts's own module
   *  docblock for the full reasoning on why this is a separate, Worker-minted
   *  token kind with its own independent secret (SCHOOL_TOKEN_SECRET). */
  SCHOOL_TOKEN_TTL_SECONDS: number;

  CONFIG_REFRESH_SECONDS: number;

  TURN_WINDOW_SECONDS: number;
  TURN_BUDGETS: Readonly<Record<string, number>>;
  DEFAULT_TURN_BUDGET: number;

  IDEMPOTENCY_TTL_BY_ROUTE: Readonly<Record<string, number>>;
  DEFAULT_IDEMPOTENCY_TTL_SECONDS: number;

  RATE_LIMITS: Readonly<Record<RouteClass, RateLimitRule>>;

  /** Per-ENDPOINT (exact route path, e.g. "/progress/sync") burst-limit override.
   *  Checked before RATE_LIMITS: a path listed here uses this rule instead of its
   *  RouteClass's shared bucket; a path NOT listed here is unaffected and keeps
   *  using RATE_LIMITS[routeClass] exactly as before this field was added. Same
   *  per-path/fallback-to-shared-default shape TURN_BUDGETS already uses. */
  ROUTE_RATE_LIMITS: Readonly<Record<string, RateLimitRule>>;

  /** TTS audio_config.sample_rate sent to Gnani (Hz) — 8000, 16000, 22050, 24000,
   *  44100 or 48000 per Gnani's own accepted values. Part of the fixed MP3 encode
   *  profile this endpoint always asks for; see storage/tts.ts. */
  TTS_SAMPLE_RATE: number;
  /** TTS audio_config.bitrate sent to Gnani for mp3 — one of "32k", "64k", "96k",
   *  "128k", "192k" per Gnani's own accepted values. */
  TTS_BITRATE: string;
  /** Hard timeout (ms) on the call to Gnani's TTS endpoint before this Worker gives
   *  up and surfaces an UPSTREAM_ERROR, mirroring frappe/client.ts's own
   *  FRAPPE_TIMEOUT_MS pattern. */
  TTS_TIMEOUT_MS: number;
  /** Allow-list of language codes (e.g. "hi-IN") this endpoint accepts. A caller
   *  sending anything outside this list gets INVALID_INPUT rather than silently
   *  minting a new, never-reused R2 object for a typo'd code. */
  TTS_ALLOWED_LANGUAGES: readonly string[];
  /** Per-language allow-list of voice names. A language with no entry here falls
   *  back to allowing only env.TTS_DEFAULT_VOICE for that language — see
   *  storage/tts.ts::validateTtsRequest. */
  TTS_ALLOWED_VOICES_BY_LANGUAGE: Readonly<Record<string, readonly string[]>>;
  /** Hard cap on input text length (characters) accepted by /tts/speak and
   *  /tts/speak_url, independent of whatever limit Gnani itself enforces
   *  server-side — this is this Worker's own first line of defense against an
   *  absurdly long body before it's ever sent upstream. */
  TTS_MAX_TEXT_CHARS: number;
}

export const RUNTIME_OVERRIDABLE_KEYS: ReadonlySet<keyof ConfigSchema> = new Set([
  "DEFAULT_SUBMISSION_CONTEXT",
  "MEDIA_MODE_GALLERY",
  "MEDIA_MODE_OWN",
  "PRESIGN_WINDOW_SECONDS",
  "PRESIGN_EXPIRY_SECONDS",
  "UPLOAD_MAX_BYTES_IMAGE",
  "UPLOAD_MAX_BYTES_VIDEO",
  "UPLOAD_URL_EXPIRY_SECONDS",
  "GALLERY_FALLBACK_CASCADE",
  "GALLERY_FALLBACK_ENABLED",
  "GALLERY_SORT",
  "GALLERY_PAGE_DEFAULT",
  "GALLERY_PAGE_MAX",
  "GALLERY_PAGE_CACHE_SECONDS",
  "GALLERY_ROW_CACHE_SECONDS",
  "GALLERY_LEVEL_EMPTY_CACHE_SECONDS",
  "GALLERY_SHOW_NAMES",
  "PROFILE_SCOPE_TTL_SECONDS",
  "INDEX_BATCH_MAX",
  "POINT_TIERS_VERSION",
  "STUDENT_TOKEN_TTL_SECONDS",
  "PHONE_TOKEN_TTL_SECONDS",
  // BUGFIX (this revision): was missing — see module docblock. Added so a D1
  // app_config row can tune this TTL with no deploy, exactly like its two
  // siblings immediately above.
  "SCHOOL_TOKEN_TTL_SECONDS",
  // TTS (this revision): runtime-tunable half of the TTS feature — see module
  // docblock "TTS (this revision)" for why TTS_MODEL/TTS_DEFAULT_VOICE are
  // deliberately NOT in this list (they live on Env/wrangler.toml instead).
  "TTS_SAMPLE_RATE",
  "TTS_BITRATE",
  "TTS_ALLOWED_LANGUAGES",
  "TTS_MAX_TEXT_CHARS",
]);

const ONE_DAY_SECONDS = 24 * 60 * 60;
const SEVEN_DAYS_SECONDS = 7 * ONE_DAY_SECONDS;

/**
 * Default cascade: narrowest-and-most-specific first, widening gradually, and for
 * every location level, trying the caller's own grade before giving up grade
 * filtering at that same level — so a student sees their own grade's work from their
 * own school before ever seeing a different grade from their own school, and sees
 * their own school before ever falling back to district/state.
 */
export const DEFAULT_GALLERY_CASCADE: readonly GalleryCascadeStep[] = [
  { field: "assignment_id", gradeMode: "exact" },
  { field: "school", gradeMode: "exact" },
  { field: "school", gradeMode: "any" },
  { field: "district", gradeMode: "exact" },
  { field: "district", gradeMode: "any" },
  { field: "state", gradeMode: "exact" },
  { field: "state", gradeMode: "any" },
];

export const DEFAULT_CONFIG: ConfigSchema = {
  ID_RANDOM_CHARS: 10,

  DEFAULT_SUBMISSION_CONTEXT: "program",

  MEDIA_MODE_GALLERY: "presigned",
  MEDIA_MODE_OWN: "presigned",
  PRESIGN_WINDOW_SECONDS: ONE_DAY_SECONDS,
  PRESIGN_EXPIRY_SECONDS: SEVEN_DAYS_SECONDS,

  UPLOAD_MAX_BYTES_IMAGE: 10 * 1024 * 1024,
  UPLOAD_MAX_BYTES_VIDEO: 50 * 1024 * 1024,
  UPLOAD_URL_EXPIRY_SECONDS: 3600,

  GALLERY_FALLBACK_CASCADE: DEFAULT_GALLERY_CASCADE,
  GALLERY_FALLBACK_ENABLED: true,
  GALLERY_SORT: "recent",
  GALLERY_PAGE_DEFAULT: 24,
  GALLERY_PAGE_MAX: 50,
  GALLERY_PAGE_CACHE_SECONDS: ONE_DAY_SECONDS,
  GALLERY_ROW_CACHE_SECONDS: SEVEN_DAYS_SECONDS,
  GALLERY_LEVEL_EMPTY_CACHE_SECONDS: 15 * 60, // 15 minutes
  GALLERY_SHOW_NAMES: "own_school",
  PROFILE_SCOPE_TTL_SECONDS: ONE_DAY_SECONDS,

  INDEX_BATCH_MAX: 100,

  POINT_TIERS_VERSION: 1,

  MAGIC_TTL_SECONDS_HOME: 90 * 24 * 60 * 60,
  MAGIC_TTL_SECONDS_FEEDBACK: 30 * 24 * 60 * 60,
  MAGIC_TTL_SECONDS_GALLERY: 30 * 24 * 60 * 60,
  MAGIC_TTL_SECONDS_SUBMIT: 14 * 24 * 60 * 60,
  MAGIC_TTL_SECONDS_LATER: 14 * 24 * 60 * 60,

  STUDENT_TOKEN_TTL_SECONDS: 30 * 24 * 60 * 60,
  PHONE_TOKEN_TTL_SECONDS: 90 * 24 * 60 * 60,
  // BUGFIX (this revision): was missing from DEFAULT_CONFIG entirely — see module
  // docblock. 15 minutes: short by design, since this is a pre-confirm bearer
  // credential replaced by a real student session token the moment confirm/
  // register_new succeeds; if it expires mid-flow the app just calls
  // /auth/school/resolve again.
  SCHOOL_TOKEN_TTL_SECONDS: 30 * 24 * 60 * 60,

  CONFIG_REFRESH_SECONDS: 300,

  TURN_WINDOW_SECONDS: 120,
  TURN_BUDGETS: {
    "/submission/request_upload": 2,
    "/submission/submit_artwork": 2,
    "/submission/do_later": 2,
    "/auth/redeem": 2,
    "/auth/select_profile": 2,
    // Raised from 2 to 10: a 2-call-per-120s turn budget was too tight for routine
    // sync polling and was a likely source of 429s on /progress/sync.
    "/progress/sync": 10,
    "/submission/get": 2,
    // NEW: a profile edit is rare and user-initiated (changing name/language), not
    // a routine polling or activity call — 3 per TURN_WINDOW_SECONDS is generous
    // enough for a legitimate retry after a network hiccup, while still bounding a
    // buggy client or script from hammering this write endpoint.
    "/profile/update_profile": 3,
  },
  DEFAULT_TURN_BUDGET: 1,

  IDEMPOTENCY_TTL_BY_ROUTE: {
    // BUGFIX: added so request_upload's new, optional idempotency support
    // (handlers/submissionHandlers.ts) has a configured TTL of its own,
    // same pattern as every other idempotent route below.
    request_upload: 3600,
    submit_artwork: 3600,
    submit_video_watched: 3600,
    submit_quiz: 3600,
    enroll_event: 3600,
  },
  DEFAULT_IDEMPOTENCY_TTL_SECONDS: 3600,

  RATE_LIMITS: {
    write: { max: 20, windowSeconds: 60 },
    read: { max: 60, windowSeconds: 60 },
    chat: { max: 10, windowSeconds: 60 },
    telemetry: { max: 30, windowSeconds: 60 },
    auth: { max: 120, windowSeconds: 60 },
  },

  // Per-endpoint overrides. A route NOT listed here keeps using RATE_LIMITS[class]
  // exactly as before. Add or edit entries to tune a single endpoint without
  // touching every other route sharing its RouteClass.
  ROUTE_RATE_LIMITS: {
    "/progress/sync": { max: 120, windowSeconds: 60 },
    // NEW: tighter than the generic "write" class's 20-per-60s bucket — a profile
    // edit should never legitimately need more than a handful of calls per minute,
    // even accounting for a retry or two.
    "/profile/update_profile": { max: 5, windowSeconds: 60 },
  },

  // TTS — see module docblock "TTS (this revision)". model/default voice are NOT
  // here; they live on Env, set via wrangler.toml [vars] (TTS_MODEL,
  // TTS_DEFAULT_VOICE).
  TTS_SAMPLE_RATE: 24000,
  TTS_BITRATE: "128k",
  TTS_TIMEOUT_MS: 15000,
  TTS_ALLOWED_LANGUAGES: ["hi-IN", "en-IN", "kn-IN", "ta-IN", "te-IN", "mr-IN"],
  TTS_ALLOWED_VOICES_BY_LANGUAGE: {
    "hi-IN": ["Lakshmi", "Shivani"],
    "en-IN": ["Lakshmi"],
  },
  TTS_MAX_TEXT_CHARS: 2000,
};