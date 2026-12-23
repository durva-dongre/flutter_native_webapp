/**
 * storage/tts.ts — text-to-speech via Gnani/Vachana (api.vachana.ai), cached in R2 by
 * (language, voice, model, text) so the same line of dynamic text is never synthesized
 * twice. Output is ALWAYS mp3 — container/bitrate/sample_rate are fixed server-side,
 * never accepted from the caller, so every cached object is byte-for-byte reproducible
 * from its cache key alone.
 *
 * R2 ACCESS — EXTERNAL ACCOUNT, NOT A BINDING: this bucket lives on a different
 * Cloudflare account than the one this Worker is deployed to, so it CANNOT be wired up
 * as a `[[r2_buckets]]` binding in wrangler.toml (bindings only resolve buckets on the
 * Worker's own account). This mirrors exactly how storage/r2.ts already talks to
 * R2_SUBMISSIONS_BUCKET_NAME: every read/write here goes over R2's S3-compatible REST
 * API, signed with SigV4 using R2 API-token credentials (R2_ACCESS_KEY_ID /
 * R2_SECRET_ACCESS_KEY) and an explicit R2_ACCOUNT_ID naming which account the bucket
 * lives on — NOT the Worker's own account ID. The same R2_ACCESS_KEY_ID /
 * R2_SECRET_ACCESS_KEY pair already used for submissions/gallery is reused here by
 * default (see TtsEnv below, and env.ts where TTS_R2_* falls back to R2_*); if TTS
 * audio ever needs to live under a different R2 API token than submissions, give it its
 * own TTS_R2_ACCESS_KEY_ID / TTS_R2_SECRET_ACCESS_KEY / TTS_R2_ACCOUNT_ID vars instead
 * and wire them through the same way.
 *
 * SECRET vs CONFIG split:
 *   - GNANI_API_KEY and the R2 credentials are Worker SECRETS (wrangler secret put),
 *     never plain [vars] and never read through config/index.ts's D1-overridable
 *     layer — same treatment as every other credential in this codebase
 *     (FRAPPE_API_SECRET, MAGIC_LINK_SECRET, GCS_SERVICE_ACCOUNT_JSON, ...).
 *   - model and default voice are plain, non-secret [vars] in wrangler.toml
 *     (TTS_MODEL, TTS_DEFAULT_VOICE) — operational knobs an engineer should be able
 *     to change per-environment (staging vs production) or roll out a new Timbre
 *     version without touching code, without needing secret-store access to do it.
 *     They are read directly off Env (not through config/index.ts's D1-overridable
 *     ConfigSchema) because they are deploy-time, per-environment constants, not a
 *     runtime business knob Ops needs to tune without a redeploy.
 *   - TTS_AUDIO_BUCKET_NAME and TTS_R2_ACCOUNT_ID are plain [vars] (not secrets) —
 *     a bucket name and an account id are not sensitive on their own (exactly how
 *     R2_SUBMISSIONS_BUCKET_NAME / R2_ACCOUNT_ID are already plain vars), only the
 *     access key pair that can act against them is.
 *
 * CACHE KEY — R2 object key shape:
 *   tts/{language}/{voiceSlug}/{modelSlug}/{sha256(text)}.mp3
 * language-first so a bucket browser/CDN path reads naturally per-locale (Contract-
 * style organization, matching how gallery/object keys in this codebase are always
 * structured for a human to reason about from the key alone — see storage/keys.ts).
 * voice and model are folded into the path (not the hash) so switching voice/model
 * for the same text is a different object, never a cache collision, and so a prefix
 * list (e.g. "clear every Lakshmi clip") is possible without reading object bodies.
 * The text itself is hashed — never embedded raw in the key — because dynamic text
 * can be arbitrary length, contain characters unsafe in an object key path segment,
 * and because the key must stay short regardless of input size. Hashing (not the raw
 * text) is also what makes the cache correct: two requests for the exact same text are
 * guaranteed to collide on the exact same key, two different texts are not.
 *
 * CACHE SEMANTICS — this is a pure content-addressed cache with NO TTL and NO
 * invalidation path: a given (language, voice, model, text) tuple always produces the
 * same audio, so once synthesized it is correct forever and is served straight from
 * R2 on every subsequent call with zero calls to Gnani. If the model or default voice
 * is ever changed in wrangler.toml, that simply starts writing to a NEW set of keys
 * (model/voice are part of the path) — old cached clips under the previous
 * model/voice stay put, untouched, and are just never read again unless something
 * explicitly asks for that old model/voice.
 *
 * FAILURE MODE — if the Gnani call fails, nothing is written to R2 (so a future retry
 * is never permanently poisoned by a failed attempt) and the caller gets a thrown
 * AppError (upstreamError), exactly how frappe/client.ts's own upstream-call failures
 * are surfaced.
 *
 * TYPING NOTE (fix): every helper below that used to hand back/accept a raw
 * `ArrayBuffer` for a HASH/HMAC result now works in terms of `Uint8Array` end-to-end
 * instead. Under the current `lib.webworker.d.ts`, `Uint8Array.buffer` is typed as
 * `ArrayBufferLike` (it can legally be a `SharedArrayBuffer`), which is NOT assignable
 * to the `ArrayBuffer`-shaped `BufferSource` overloads that functions like
 * `crypto.subtle.digest()` / `.sign()` expect. The old code reached for
 * `signatureBytes.buffer as ArrayBuffer` to paper over that — a type assertion that
 * doesn't change the real runtime type and that TS (correctly) stopped accepting for
 * this overload. Passing the `Uint8Array` view itself (never its raw `.buffer`) to
 * WebCrypto and friends sidesteps the mismatch entirely and is also just the more
 * correct thing to do.
 */

import { upstreamError, invalidInput } from "../env";

export interface TtsEnv {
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

  /** Plain var — name of the R2 bucket TTS clips are cached in. This bucket lives on
   *  a DIFFERENT Cloudflare account than the one this Worker is deployed to (same
   *  situation as R2_SUBMISSIONS_BUCKET_NAME), so it is reached via signed REST calls
   *  below, never a `[[r2_buckets]]` binding. */
  TTS_AUDIO_BUCKET_NAME: string;
  /** Plain var — the Cloudflare account ID that OWNS the TTS R2 bucket (not this
   *  Worker's own account). Defaults to reusing R2_ACCOUNT_ID if the TTS bucket lives
   *  on the same external account as the submissions/gallery bucket; set a distinct
   *  value if it's a third account. */
  TTS_R2_ACCOUNT_ID: string;
  /** SECRET — R2 API token access key id/secret with read+write access to the TTS
   *  bucket. Reuses the same pair as R2_ACCESS_KEY_ID/R2_SECRET_ACCESS_KEY (the same
   *  credentials already used for gallery/submissions uploads) by default — see
   *  env.ts — give TTS its own distinct R2 API token here instead if it should be
   *  scoped separately. */
  TTS_R2_ACCESS_KEY_ID: string;
  TTS_R2_SECRET_ACCESS_KEY: string;
}

export interface TtsRuntimeConfig {
  TTS_SAMPLE_RATE: number;
  TTS_BITRATE: string;
  TTS_TIMEOUT_MS: number;
  /** Per-language allow-list of BCP-47-ish codes this endpoint accepts (e.g.
   *  "hi-IN", "en-IN", "kn-IN", ...). Keeps a typo'd language from silently
   *  minting a new, never-reused R2 object on every call. */
  TTS_ALLOWED_LANGUAGES: readonly string[];
  /** Per-language allow-list of voice names Gnani exposes for that language.
   *  Keyed by language code; a language with no entry falls back to allowing
   *  only env.TTS_DEFAULT_VOICE for that language. */
  TTS_ALLOWED_VOICES_BY_LANGUAGE: Readonly<Record<string, readonly string[]>>;
  TTS_MAX_TEXT_CHARS: number;
}

const CONTENT_TYPE_MP3 = "audio/mpeg";
const EXT_MP3 = "mp3";

// ─────────────────────────────────────────────────────────────────────────
// R2 S3-compatible REST client (SigV4) — same construction as storage/r2.ts's own
// presigned-URL signer, but used here for direct GET/PUT/HEAD calls (server-to-R2,
// never a URL handed to a browser) since the Worker itself needs to read and write
// bytes, not just hand out a signable link.
//
// Every function below takes/returns Uint8Array (never a bare ArrayBuffer coerced out
// of `.buffer`) specifically to avoid the ArrayBufferLike/SharedArrayBuffer typing trap
// described in the module docblock above.
// ─────────────────────────────────────────────────────────────────────────

const R2_REGION = "auto";
const R2_SERVICE = "s3";

function toHex(bytes: Uint8Array): string {
  return [...bytes].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/**
 * Re-views a Uint8Array over a guaranteed plain `ArrayBuffer`.
 *
 * `Uint8Array`'s type parameter is `ArrayBufferLike`, which admits `SharedArrayBuffer`
 * as well as `ArrayBuffer` — so under the current `lib.webworker.d.ts`,
 * `Uint8Array<ArrayBufferLike>` is NOT assignable to `BufferSource`
 * (`ArrayBufferView<ArrayBuffer>`), and every WebCrypto call below
 * (`subtle.digest` / `subtle.sign` / `subtle.importKey`) rejects it at the type level,
 * even though at runtime these views are never actually backed by a
 * SharedArrayBuffer. `.slice()` always allocates a fresh, freestanding `ArrayBuffer`
 * for the copy, so the result's type is concretely `Uint8Array<ArrayBuffer>` — no
 * unsound `as ArrayBuffer` cast needed, and no behavior change (the data layout is
 * identical, just a small allocation on each hash/hmac call).
 */
function asBufferBacked(bytes: Uint8Array): Uint8Array<ArrayBuffer> {
  return bytes.slice();
}

async function sha256Bytes(data: Uint8Array | string): Promise<Uint8Array> {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : asBufferBacked(data);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return new Uint8Array(digest);
}

async function sha256Hex(data: Uint8Array | string): Promise<string> {
  return toHex(await sha256Bytes(data));
}

async function hmacRaw(keyBytes: Uint8Array, data: string): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey(
    "raw",
    asBufferBacked(keyBytes),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(data));
  return new Uint8Array(sig);
}

function dateStamp(d: Date): string {
  return d.toISOString().slice(0, 10).replace(/-/g, "");
}
function amzDate(d: Date): string {
  return d.toISOString().replace(/[:-]|\.\d{3}/g, "");
}

async function derivedSigningKey(secretAccessKey: string, dstamp: string): Promise<Uint8Array> {
  const encoder = new TextEncoder();
  const kDate = await hmacRaw(encoder.encode(`AWS4${secretAccessKey}`), dstamp);
  const kRegion = await hmacRaw(kDate, R2_REGION);
  const kService = await hmacRaw(kRegion, R2_SERVICE);
  return hmacRaw(kService, "aws4_request");
}

interface R2Credentials {
  accountId: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucket: string;
}

interface SignedRequestParams {
  method: "GET" | "PUT" | "HEAD";
  objectKey: string;
  body?: Uint8Array;
  contentType?: string;
}

/**
 * Signs one SigV4 request against the R2 S3 API for a single object, returning the
 * exact URL + headers to fetch() with. Payload is SHA-256-hashed and signed properly
 * (not UNSIGNED-PAYLOAD, since this is a direct call we make ourselves rather than a
 * presigned URL handed to a browser) — this is the standard "signed request" shape,
 * distinct from storage/r2.ts's presigned-URL-for-a-browser shape.
 */
async function signR2Request(
  creds: R2Credentials,
  params: SignedRequestParams
): Promise<{ url: string; headers: Record<string, string> }> {
  const now = new Date();
  const dstamp = dateStamp(now);
  const amz = amzDate(now);
  const credentialScope = `${dstamp}/${R2_REGION}/${R2_SERVICE}/aws4_request`;
  const credential = `${creds.accessKeyId}/${credentialScope}`;
  const host = `${creds.accountId}.r2.cloudflarestorage.com`;
  const canonicalUri = `/${creds.bucket}/${params.objectKey.split("/").map(encodeURIComponent).join("/")}`;

  const payloadHash = params.body ? await sha256Hex(params.body) : await sha256Hex("");

  const headerEntries: Array<[string, string]> = [
    ["host", host],
    ["x-amz-content-sha256", payloadHash],
    ["x-amz-date", amz],
  ];
  if (params.contentType) headerEntries.push(["content-type", params.contentType]);

  headerEntries.sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
  const signedHeaders = headerEntries.map(([k]) => k).join(";");
  const canonicalHeaders = headerEntries.map(([k, v]) => `${k}:${v.trim()}\n`).join("");

  const canonicalRequest = [params.method, canonicalUri, "", canonicalHeaders, signedHeaders, payloadHash].join("\n");
  const hashedCanonicalRequest = await sha256Hex(canonicalRequest);
  const stringToSign = ["AWS4-HMAC-SHA256", amz, credentialScope, hashedCanonicalRequest].join("\n");

  const signingKey = await derivedSigningKey(creds.secretAccessKey, dstamp);
  const signatureBytes = await hmacRaw(signingKey, stringToSign);
  const signature = toHex(signatureBytes);

  const authorization =
    `AWS4-HMAC-SHA256 Credential=${credential}, SignedHeaders=${signedHeaders}, Signature=${signature}`;

  const headers: Record<string, string> = {
    host,
    "x-amz-content-sha256": payloadHash,
    "x-amz-date": amz,
    authorization,
  };
  if (params.contentType) headers["content-type"] = params.contentType;

  return { url: `https://${host}${canonicalUri}`, headers };
}

function r2CredsFromEnv(env: TtsEnv): R2Credentials {
  return {
    accountId: env.TTS_R2_ACCOUNT_ID,
    accessKeyId: env.TTS_R2_ACCESS_KEY_ID,
    secretAccessKey: env.TTS_R2_SECRET_ACCESS_KEY,
    bucket: env.TTS_AUDIO_BUCKET_NAME,
  };
}

/** GET an object from the external TTS R2 bucket. Returns null on a 404 (cache miss);
 *  throws on any other non-2xx (a real R2/network problem, distinct from "not cached
 *  yet"). */
async function r2GetObject(env: TtsEnv, objectKey: string): Promise<{ body: Uint8Array; contentType: string } | null> {
  const creds = r2CredsFromEnv(env);
  const { url, headers } = await signR2Request(creds, { method: "GET", objectKey });

  const res = await fetch(url, { method: "GET", headers });
  if (res.status === 404) return null;
  if (!res.ok) {
    const text = await res.text().catch(() => "");
    throw upstreamError(`R2 GET failed for tts object "${objectKey}": ${res.status} ${text.slice(0, 300)}`);
  }

  const body = new Uint8Array(await res.arrayBuffer());
  const contentType = res.headers.get("content-type") ?? CONTENT_TYPE_MP3;
  return { body, contentType };
}

/** PUT an object into the external TTS R2 bucket. */
async function r2PutObject(env: TtsEnv, objectKey: string, body: Uint8Array, contentType: string): Promise<void> {
  const creds = r2CredsFromEnv(env);
  const { url, headers } = await signR2Request(creds, { method: "PUT", objectKey, body, contentType });

  // fetch()'s RequestInit.body has the exact same ArrayBufferLike/BufferSource typing
  // trap as WebCrypto (see asBufferBacked's own doc comment) — route through the same
  // helper rather than an `as BodyInit` cast.
  const res = await fetch(url, { method: "PUT", headers, body: asBufferBacked(body) });
  if (!res.ok) {
    const text = await res.text().catch(() => "");
    throw upstreamError(`R2 PUT failed for tts object "${objectKey}": ${res.status} ${text.slice(0, 300)}`);
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Cache key construction
// ─────────────────────────────────────────────────────────────────────────

// Fixed, server-controlled audio_config — never accepted from the request body.
// Keeping this as a constant (rather than letting sample_rate/bitrate flow through
// from the request) means the R2 cache key never needs to encode them: this endpoint
// only ever produces exactly one MP3 profile, so "the text/voice/model/language"
// fully determines the bytes.
function buildAudioConfig(cfg: Pick<TtsRuntimeConfig, "TTS_SAMPLE_RATE" | "TTS_BITRATE">) {
  return {
    container: "mp3" as const,
    sample_rate: cfg.TTS_SAMPLE_RATE,
    bitrate: cfg.TTS_BITRATE,
  };
}

// Safe-for-R2-key-path-segment slug. Voice/model names are short, server-known
// strings (never raw user text) — e.g. Gnani's real model identifiers look like
// "timbre-v3.0" (the dot is REQUIRED by Gnani's API — see callGnaniTts's `model`
// field below, which sends env.TTS_MODEL verbatim, never the slugged version) — so
// a reversible-enough transform (swap any character outside [A-Za-z0-9_-] for "-")
// is what's wanted for the R2 path segment, rather than throwing invalidInput for a
// value that is perfectly valid to send to Gnani. This is a path-shaping step, not
// an input-validation boundary: only the OBJECT KEY uses the slug; the raw values
// (env.TTS_MODEL, env.TTS_DEFAULT_VOICE, the caller's language/voice) are always
// what's actually sent to Gnani. Distinct model/voice/language strings never
// collide on the same slug in practice (the small, server-controlled vocabularies
// in use here differ in more than just punctuation).
const PATH_SEGMENT_MAX_CHARS = 64;
const UNSAFE_PATH_CHARS = /[^A-Za-z0-9_-]/g;

function slugForPath(value: string, label: string): string {
  if (!value || value.length > PATH_SEGMENT_MAX_CHARS) {
    throw invalidInput(`${label} missing or exceeds ${PATH_SEGMENT_MAX_CHARS} characters`);
  }
  return value.replace(UNSAFE_PATH_CHARS, "-");
}

async function sha256HexOfText(input: string): Promise<string> {
  return sha256Hex(input);
}

export interface TtsRequestParams {
  text: string;
  language: string;
  voice: string;
}

export interface TtsObjectKeyParams {
  language: string;
  voice: string;
  model: string;
  text: string;
}

/**
 * Builds the R2 object key for one (language, voice, model, text) tuple. Exported
 * separately from the fetch/generate flow so a caller (e.g. an admin "pre-warm" or
 * "purge" tool) can compute the same key without round-tripping through Gnani.
 */
export async function ttsObjectKey(params: TtsObjectKeyParams): Promise<string> {
  const language = slugForPath(params.language, "language");
  const voice = slugForPath(params.voice, "voice");
  const model = slugForPath(params.model, "model");
  const textHash = await sha256HexOfText(params.text);
  return `tts/${language}/${voice}/${model}/${textHash}.${EXT_MP3}`;
}

export function validateTtsRequest(
  params: { text?: unknown; language?: unknown; voice?: unknown },
  env: Pick<TtsEnv, "TTS_DEFAULT_VOICE">,
  cfg: TtsRuntimeConfig
): TtsRequestParams {
  if (typeof params.text !== "string" || params.text.trim().length === 0) {
    throw invalidInput("text missing or empty");
  }
  if (params.text.length > cfg.TTS_MAX_TEXT_CHARS) {
    throw invalidInput(`text exceeds the maximum of ${cfg.TTS_MAX_TEXT_CHARS} characters`);
  }

  if (params.language !== undefined && typeof params.language !== "string") {
    throw invalidInput("language must be a string");
  }
  const language = params.language ?? undefined;
  if (!language || !cfg.TTS_ALLOWED_LANGUAGES.includes(language)) {
    throw invalidInput(
      `language missing or not supported (accepted: ${cfg.TTS_ALLOWED_LANGUAGES.join(", ")})`
    );
  }

  if (params.voice !== undefined && typeof params.voice !== "string") {
    throw invalidInput("voice must be a string");
  }
  const voice = params.voice ?? env.TTS_DEFAULT_VOICE;
  const allowedVoices = cfg.TTS_ALLOWED_VOICES_BY_LANGUAGE[language] ?? [env.TTS_DEFAULT_VOICE];
  if (!allowedVoices.includes(voice)) {
    throw invalidInput(`voice "${voice}" is not supported for language "${language}" (accepted: ${allowedVoices.join(", ")})`);
  }

  return { text: params.text, language, voice };
}

async function callGnaniTts(
  env: TtsEnv,
  cfg: Pick<TtsRuntimeConfig, "TTS_SAMPLE_RATE" | "TTS_BITRATE" | "TTS_TIMEOUT_MS">,
  params: TtsRequestParams
): Promise<Uint8Array> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), cfg.TTS_TIMEOUT_MS);

  try {
    const res = await fetch(env.GNANI_TTS_BASE_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-API-Key-ID": env.GNANI_API_KEY,
      },
      body: JSON.stringify({
        text: params.text,
        voice: params.voice,
        model: env.TTS_MODEL,
        language: params.language,
        audio_config: buildAudioConfig(cfg),
      }),
      signal: controller.signal,
    });

    if (!res.ok) {
      const text = await res.text().catch(() => "");
      throw upstreamError(`Gnani TTS call failed: ${res.status} ${text.slice(0, 500)}`);
    }

    const contentType = res.headers.get("content-type") ?? "";
    if (!contentType.includes("audio/mpeg") && !contentType.includes("application/octet-stream")) {
      // Not fatal on its own (some gateways mislabel content-type), but worth
      // surfacing loudly if Gnani ever starts returning e.g. a JSON error body
      // with a 200 status — we'd otherwise cache garbage as "speech.mp3".
      console.error(`[tts] unexpected content-type from Gnani TTS: "${contentType}"`);
    }

    return new Uint8Array(await res.arrayBuffer());
  } catch (err) {
    if (err instanceof Error && err.name === "AbortError") {
      throw upstreamError(`Gnani TTS call timed out after ${cfg.TTS_TIMEOUT_MS}ms`);
    }
    throw err;
  } finally {
    clearTimeout(timer);
  }
}

export interface TtsResult {
  objectKey: string;
  body: Uint8Array;
  contentType: string;
  cacheHit: boolean;
  contentLength: number;
}

/**
 * The one entry point: resolve (language, voice, text) → mp3 bytes, going through the
 * external R2 bucket first. On a cache hit, Gnani is never called. On a miss,
 * synthesizes via Gnani, writes the result to R2 (so every subsequent call for the
 * same tuple is a hit), and returns the freshly synthesized bytes directly (no extra
 * R2 round-trip read-after-write).
 */
export async function getOrCreateTtsAudio(
  env: TtsEnv,
  cfg: TtsRuntimeConfig,
  params: TtsRequestParams
): Promise<TtsResult> {
  const objectKey = await ttsObjectKey({
    language: params.language,
    voice: params.voice,
    model: env.TTS_MODEL,
    text: params.text,
  });

  const existing = await r2GetObject(env, objectKey);
  if (existing) {
    return {
      objectKey,
      body: existing.body,
      contentType: existing.contentType,
      cacheHit: true,
      contentLength: existing.body.byteLength,
    };
  }

  const audioBytes = await callGnaniTts(env, cfg, params);

  await r2PutObject(env, objectKey, audioBytes, CONTENT_TYPE_MP3);

  return {
    objectKey,
    body: audioBytes,
    contentType: CONTENT_TYPE_MP3,
    cacheHit: false,
    contentLength: audioBytes.byteLength,
  };
}