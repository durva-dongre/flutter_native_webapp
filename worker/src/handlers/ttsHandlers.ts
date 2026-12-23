/**
 * handlers/ttsHandlers.ts — POST /tts/speak.
 *
 * Accepts { text, language, voice? }, returns the synthesized MP3 bytes directly
 * (audio/mpeg body), backed by an R2 cache keyed on (language, voice, model, text) —
 * see storage/tts.ts for the full caching contract. Output format is always MP3;
 * there is no format/container field on this endpoint at all, by design (one encode
 * profile = one cache key per text, forever).
 *
 * model and the default voice come from env (TTS_MODEL / TTS_DEFAULT_VOICE), plain
 * [vars] in wrangler.toml — see storage/tts.ts's module docblock for why those are
 * config-file vars rather than secrets or D1-overridable ConfigSchema fields.
 * GNANI_API_KEY is a real secret and is never read by this handler directly — it only
 * ever flows through storage/tts.ts's own call to Gnani.
 *
 * Auth: requires a student bearer token, same as every other non-auth route in this
 * app — swap requireStudentToken for a different guard here if this needs to be
 * reachable by some other caller (e.g. an internal content-authoring tool), following
 * the same pattern as requireSchoolToken / requireInternalSecret elsewhere in this
 * codebase.
 */

import { requireStudentToken } from "../auth/middleware";
import type { Env } from "../env";
import { ok } from "../util/errors";
import { enforceRateLimit } from "../util/rateLimit";
import { config } from "../config/index";
import { getOrCreateTtsAudio, validateTtsRequest } from "../storage/tts";
import { collectTelemetry } from "../telemetry/collector";
import type { RequestAnalyticsContext } from "../router";

const ROUTE_TTS_SPEAK = "/tts/speak";

interface SpeakBody {
  text?: unknown;
  language?: unknown;
  voice?: unknown;
  _t?: unknown;
}

/**
 * Re-views a Uint8Array over a guaranteed plain `ArrayBuffer`.
 *
 * `storage/tts.ts`'s `TtsResult.body` is a `Uint8Array<ArrayBufferLike>` — its type
 * parameter admits `SharedArrayBuffer` as well as `ArrayBuffer`, which under the
 * current `lib.webworker.d.ts` is NOT assignable to the `BodyInit` the `Response`
 * constructor expects (`BodyInit` requires an `ArrayBufferView<ArrayBuffer>` for a
 * typed-array body). `.slice()` always allocates a fresh, freestanding `ArrayBuffer`
 * for the copy, so the result types as `Uint8Array<ArrayBuffer>` and satisfies
 * `BodyInit` with no unsound cast. Same helper/same reasoning as storage/tts.ts.
 */
function asBufferBacked(bytes: Uint8Array): Uint8Array<ArrayBuffer> {
  return bytes.slice();
}

async function speak(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { studentId } = await requireStudentToken(req, env);
  setStudentId(studentId);
  await enforceRateLimit(env, studentId, "read", ROUTE_TTS_SPEAK, analytics, ctx);

  const cfg = config(env, env as unknown as Record<string, string>, ctx);
  const body = (await req.json().catch(() => ({}))) as SpeakBody;

  const params = validateTtsRequest(body, env, cfg);

  const result = await getOrCreateTtsAudio(env, cfg, params);

  ctx.waitUntil(collectTelemetry(env, studentId, body._t).catch(() => {}));

  const headers = new Headers({
    "content-type": result.contentType,
    "cache-control": "public, max-age=31536000, immutable",
    "x-tts-cache": result.cacheHit ? "hit" : "miss",
    "x-tts-object-key": result.objectKey,
  });
  if (result.contentLength !== undefined) {
    headers.set("content-length", String(result.contentLength));
  }

  return new Response(asBufferBacked(result.body), { status: 200, headers });
}

/**
 * POST /tts/speak_url — like `speak`, but returns JSON describing the cached object
 * (object key, cache hit/miss, size) instead of streaming audio bytes inline. Useful
 * for a client that wants to pre-warm the cache for a batch of phrases (e.g. every
 * line in a lesson) ahead of time, or just check whether a clip already exists,
 * without pulling the bytes back on every single call. Generates the clip first if it
 * doesn't exist yet — so calling this is itself a valid "pre-warm" action.
 */
async function speakMeta(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { studentId } = await requireStudentToken(req, env);
  setStudentId(studentId);
  await enforceRateLimit(env, studentId, "read", ROUTE_TTS_SPEAK, analytics, ctx);

  const cfg = config(env, env as unknown as Record<string, string>, ctx);
  const body = (await req.json().catch(() => ({}))) as SpeakBody;

  const params = validateTtsRequest(body, env, cfg);
  const result = await getOrCreateTtsAudio(env, cfg, params);

  ctx.waitUntil(collectTelemetry(env, studentId, body._t).catch(() => {}));

  return ok({
    object_key: result.objectKey,
    cache_hit: result.cacheHit,
    content_type: result.contentType,
    bytes: result.contentLength ?? null,
  });
}

export const ttsHandlers = { speak, speakMeta };