import { authHandlers } from "./handlers/authHandlers";
import { schoolHandlers } from "./handlers/schoolHandlers";
import { profileHandlers } from "./handlers/profileHandlers";
import { progressHandlers } from "./handlers/progressHandlers";
import { submissionHandlers } from "./handlers/submissionHandlers";
import { uploadProxyHandlers } from "./handlers/uploadProxyHandlers";
import { galleryHandlers } from "./handlers/galleryHandlers";
import { chatHandlers } from "./handlers/chatHandlers";
import { eventHandlers } from "./handlers/eventHandlers";
import { telemetryHandlers } from "./handlers/telemetryHandlers";
import { laterHandlers } from "./handlers/laterHandlers";
import { internalHandlers } from "./handlers/internalHandlers";
import { configHandlers } from "./handlers/configHandlers";
import { ttsHandlers } from "./handlers/ttsHandlers";
import { writeAnalyticsPoint, sanitizeQueryStringForAnalytics } from "./analytics/engine";
import { failFromAppError, fail } from "./util/errors";
import { AppError, type Env } from "./env";

/**
 * CORS FIX (carried over from previous revision): the preflight response's
 * Access-Control-Allow-Headers list was hardcoded to "content-type, authorization,
 * x-chat-session" — it never included "x-goog-content-length-range", a header the
 * Flutter upload client sends on every PUT (carried through from slot.headers,
 * originally meant for a direct GCS PUT). Once uploads started proxying through
 * this Worker (handlers/uploadProxyHandlers.ts), the browser's preflight OPTIONS
 * for that PUT asked "can I send x-goog-content-length-range?" and the static
 * allow-list said no — so the browser blocked the real PUT before it was ever sent,
 * surfacing as DioExceptionType.connectionError on the client with no server-side
 * log at all (the request never left the browser).
 *
 * Fixed two ways, belt-and-suspenders:
 *   1. x-goog-content-length-range added explicitly to the static allow-list.
 *   2. corsPreflightResponse now ALSO reflects back whatever the browser's own
 *      Access-Control-Request-Headers preflight header asked for, verbatim, when
 *      present — falling back to the static list only if that header is absent.
 *      This makes the preflight self-healing against any other client-sent header
 *      we haven't thought to hardcode (the same "reflect what was asked" pattern
 *      already used for Access-Control-Allow-Origin below, for the same reason:
 *      auth here is a Bearer token / embedded upload token, never an ambient
 *      cookie, so reflecting is safe — there's no CSRF surface being opened).
 *
 * NEW ROUTE (carried over): POST /profile/update_profile, write-class, backed by
 * profileHandlers.updateProfile. Registered alongside the existing
 * /profile/get_profile route for symmetry.
 *
 * SCHOOL-LOGIN ROUTES (carried over) — re-wired to match the v5 Frappe-side
 * design (tap_lms/tap_app/api/school.py) and the corresponding v5 rewrite of
 * handlers/schoolHandlers.ts:
 *   - /auth/school/find_name_in_class, /auth/school/find_name_in_school, and
 *     /auth/school/register_new remain REMOVED — the handlers they pointed at
 *     no longer exist, and the Frappe endpoints they called are no longer
 *     exposed. Leaving these routes registered against handlers that no longer
 *     exist would be a compile error; leaving them registered against some
 *     other stand-in would silently resurrect a dead code path.
 *   - /auth/school/find_class_by_code — unchanged. A 6-character class-code
 *     lookup; "write" class for the same enumeration/brute-force reasoning as
 *     api/school.py's own module docstring.
 *   - /auth/school/get_class_roster — unchanged. Returns the full roster for a
 *     class, no query; "write" class even though it performs no mutation, same
 *     rate-limit posture as the routes it replaced.
 *   - /auth/school/search_students — backed by schoolHandlers.searchStudents:
 *     searches class_id's own roster by name first, and only if that finds
 *     nothing, falls back to a schoolwide (same-grade) search that excludes
 *     students already on another active class this academic year. "write"
 *     class, same posture as find_class_by_code / get_class_roster (a realistic
 *     repeated-query surface against a single device/IP, even though it's a
 *     read).
 *   - /auth/school/resolve and /auth/school/confirm — unchanged: "auth" and
 *     "write" class respectively, same handlers, same rationale as before
 *     (resolve is guest-accessible and identity-establishing, same as
 *     /auth/redeem and /auth/select_profile; confirm is a genuine mutation).
 *
 * TTS ROUTES (this revision):
 *   - POST /tts/speak — returns synthesized MP3 bytes directly (audio/mpeg body),
 *     generating and R2-caching on a miss, serving straight from R2 on a hit. "read"
 *     class: no Frappe write happens here, and the cache makes repeat calls for the
 *     same text essentially free, so it fits the same rate-limit posture as other
 *     read routes (e.g. /gallery) rather than the tighter "write" bucket.
 *   - POST /tts/speak_url — same inputs, but returns JSON metadata (object key,
 *     cache hit/miss, size) instead of streaming bytes; useful for pre-warming a
 *     batch of phrases or checking cache status without pulling audio inline.
 *   See handlers/ttsHandlers.ts and storage/tts.ts for the full implementation.
 */

export interface RouteDefinition {
  method: "GET" | "POST" | "PUT";
  path: string;
  routeClass: "write" | "read" | "chat" | "telemetry" | "auth";
  handler: (
    req: Request,
    env: Env,
    ctx: ExecutionContext,
    setStudentId: (sid: string) => void,
    analytics: RequestAnalyticsContext
  ) => Promise<Response>;
}

export interface RequestAnalyticsContext {
  frappeMethodCalled: string | null;
  frappeCallCount: number;
  durableObjectClass: string | null;
  rateLimitRemaining: number | null;
  turnBudgetUsed: number | null;
  idempotencyRepeat: boolean | null;
  noteFrappeCall(method: string): void;
  noteDurableObject(className: string): void;
  noteRateLimit(remaining: number): void;
  noteTurnBudget(used: number): void;
  noteIdempotencyRepeat(repeat: boolean): void;
}

export function createAnalyticsContext(): RequestAnalyticsContext {
  const ctx: RequestAnalyticsContext = {
    frappeMethodCalled: null,
    frappeCallCount: 0,
    durableObjectClass: null,
    rateLimitRemaining: null,
    turnBudgetUsed: null,
    idempotencyRepeat: null,
    noteFrappeCall(method: string) {
      ctx.frappeMethodCalled = method;
      ctx.frappeCallCount += 1;
    },
    noteDurableObject(className: string) {
      ctx.durableObjectClass = className;
    },
    noteRateLimit(remaining: number) {
      ctx.rateLimitRemaining = remaining;
    },
    noteTurnBudget(used: number) {
      ctx.turnBudgetUsed = used;
    },
    noteIdempotencyRepeat(repeat: boolean) {
      ctx.idempotencyRepeat = repeat;
    },
  };
  return ctx;
}

/** Path prefix for the proxied-upload route. The token (an HMAC-signed,
 *  base64url two-part string — see storage/uploadToken.ts) is appended as the
 *  final path segment by requestUpload when it builds upload_url, and is
 *  extracted back out by uploadProxyHandlers itself from req.url — this
 *  constant only needs to agree with uploadProxyHandlers.ts and
 *  submissionHandlers.ts on where the prefix ends. */
const UPLOAD_PROXY_PATH_PREFIX = "/submission/upload/";

const ROUTES: RouteDefinition[] = [
  { method: "POST", path: "/auth/redeem", routeClass: "auth", handler: authHandlers.redeem },
  { method: "POST", path: "/auth/select_profile", routeClass: "auth", handler: authHandlers.selectProfile },

  // School-login flow — see this file's module docblock, "SCHOOL-LOGIN ROUTES".
  { method: "POST", path: "/auth/school/resolve", routeClass: "auth", handler: schoolHandlers.resolve },
  {
    method: "POST",
    path: "/auth/school/find_class_by_code",
    routeClass: "write",
    handler: schoolHandlers.findClassByCode,
  },
  {
    method: "POST",
    path: "/auth/school/get_class_roster",
    routeClass: "write",
    handler: schoolHandlers.getClassRoster,
  },
  {
    method: "POST",
    path: "/auth/school/search_students",
    routeClass: "write",
    handler: schoolHandlers.searchStudents,
  },
  { method: "POST", path: "/auth/school/confirm", routeClass: "write", handler: schoolHandlers.confirm },

  { method: "POST", path: "/profile/get_profile", routeClass: "read", handler: profileHandlers.getProfile },
  { method: "POST", path: "/profile/update_profile", routeClass: "write", handler: profileHandlers.updateProfile },
  { method: "POST", path: "/progress/submit_video_watched", routeClass: "write", handler: progressHandlers.submitVideoWatched },
  { method: "POST", path: "/progress/submit_quiz", routeClass: "write", handler: progressHandlers.submitQuiz },
  { method: "POST", path: "/progress/sync", routeClass: "read", handler: progressHandlers.sync },
  { method: "POST", path: "/progress/last_submission", routeClass: "read", handler: progressHandlers.lastSubmission },
  { method: "POST", path: "/submission/request_upload", routeClass: "write", handler: submissionHandlers.requestUpload },
  { method: "POST", path: "/submission/submit_artwork", routeClass: "write", handler: submissionHandlers.submitArtwork },
  { method: "POST", path: "/submission/list", routeClass: "read", handler: submissionHandlers.list },
  { method: "POST", path: "/submission/get", routeClass: "read", handler: submissionHandlers.get },
  { method: "POST", path: "/submission/do_later", routeClass: "write", handler: laterHandlers.doLater },
  { method: "GET", path: "/gallery", routeClass: "read", handler: galleryHandlers.gallery },
  { method: "GET", path: "/app/config", routeClass: "read", handler: configHandlers.appConfig as RouteDefinition["handler"] },
  { method: "POST", path: "/telemetry/flush", routeClass: "telemetry", handler: telemetryHandlers.flush },
  { method: "POST", path: "/tapbuddy/chat", routeClass: "chat", handler: chatHandlers.chat },
  { method: "POST", path: "/events/enroll", routeClass: "write", handler: eventHandlers.enroll },
  { method: "POST", path: "/events/is_enrolled", routeClass: "write", handler: eventHandlers.isEnrolled },

  // Text-to-speech — see module docblock "TTS ROUTES (this revision)".
  { method: "POST", path: "/tts/speak", routeClass: "read", handler: ttsHandlers.speak },
  { method: "POST", path: "/tts/speak_url", routeClass: "read", handler: ttsHandlers.speakMeta },

  {
    method: "POST",
    path: "/internal/gallery/index",
    routeClass: "write",
    handler: internalHandlers.indexBatch as RouteDefinition["handler"],
  },
  {
    method: "POST",
    path: "/internal/gallery/visibility",
    routeClass: "write",
    handler: internalHandlers.visibility as RouteDefinition["handler"],
  },
  {
    method: "POST",
    path: "/internal/gallery/known_ids",
    routeClass: "write",
    handler: internalHandlers.knownIds as RouteDefinition["handler"],
  },
];

function matchRoute(req: Request): { def: RouteDefinition; path: string } | null {
  const url = new URL(req.url);
  const path = url.pathname.replace(/\/+$/, "") || "/";
  const def = ROUTES.find((r) => r.method === req.method && r.path === path);
  return def ? { def, path } : null;
}

/** Separate prefix-match carve-out for the one route whose final path segment
 *  varies per request (the embedded upload token) — see module docblock. */
function matchUploadProxyRoute(req: Request): { def: RouteDefinition; path: string } | null {
  if (req.method !== "PUT") return null;
  const url = new URL(req.url);
  const path = url.pathname.replace(/\/+$/, "") || "/";
  if (!path.startsWith(UPLOAD_PROXY_PATH_PREFIX)) return null;
  const token = path.slice(UPLOAD_PROXY_PATH_PREFIX.length);
  if (!token) return null;

  const def: RouteDefinition = {
    method: "PUT",
    path: UPLOAD_PROXY_PATH_PREFIX,
    routeClass: "write",
    handler: uploadProxyHandlers.uploadProxy,
  };
  return { def, path };
}

// ── CORS ────────────────────────────────────────────────────────────────
// Wide open for now ("reflect whatever Origin the caller sent") — tighten this to
// a real allowlist before this matters. Safe to leave open in the meantime only
// because auth here is a Bearer token in the Authorization header (or, for the
// upload-proxy route, an embedded signed token), never an ambient cookie, so
// there's no CSRF surface being opened by reflecting every origin / every
// requested header.
function corsHeadersFor(origin: string | null): Record<string, string> {
  if (!origin) return {};
  return {
    "Access-Control-Allow-Origin": origin,
    Vary: "Origin",
  };
}

function withCors(response: Response, origin: string | null): Response {
  const extra = corsHeadersFor(origin);
  if (Object.keys(extra).length === 0) return response;
  const headers = new Headers(response.headers);
  for (const [k, v] of Object.entries(extra)) headers.set(k, v);
  return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
}

/**
 * Static fallback allow-list, used only when the browser's preflight didn't send
 * Access-Control-Request-Headers at all (rare, but keep a sane default). Includes
 * x-goog-content-length-range because the Flutter upload client always sends it
 * (carried through from slot.headers) even though, once proxied through this
 * Worker, uploadProxyHandlers.ts itself never reads it — GCS's own upload
 * validation is what originally cared about this header; it's now just inert
 * metadata as far as the Worker is concerned, but it still has to be ALLOWED
 * through the preflight or the browser blocks the real PUT before it's sent.
 */
const STATIC_ALLOWED_HEADERS = "content-type, authorization, x-chat-session, x-goog-content-length-range";

function corsPreflightResponse(req: Request, origin: string | null): Response {
  // Reflect back exactly what the browser asked to send, when it told us —
  // this makes preflight self-healing against any other client-sent header we
  // haven't hardcoded (e.g. a future GCS/R2 header, or a client lib change),
  // instead of needing another round of "add this one header" fixes.
  const requestedHeaders = req.headers.get("Access-Control-Request-Headers");
  const allowHeaders = requestedHeaders && requestedHeaders.trim() ? requestedHeaders : STATIC_ALLOWED_HEADERS;

  return new Response(null, {
    status: 204,
    headers: {
      ...corsHeadersFor(origin),
      "Access-Control-Allow-Methods": "GET, POST, PUT, OPTIONS",
      "Access-Control-Allow-Headers": allowHeaders,
      "Access-Control-Max-Age": "86400",
    },
  });
}

export async function handleRequest(req: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
  const origin = req.headers.get("Origin");

  // No route is ever registered as OPTIONS, so this must be handled before
  // matchRoute() — otherwise every browser preflight 404s before the real
  // request is even attempted.
  if (req.method === "OPTIONS") {
    return corsPreflightResponse(req, origin);
  }

  const matched = matchRoute(req) ?? matchUploadProxyRoute(req);

  if (!matched) return withCors(fail("NOT_FOUND", "No such route.", 404), origin);
  const { def, path } = matched;

  const url = new URL(req.url);
  const analytics = createAnalyticsContext();

  let studentId: string | null = null;
  let outcome: "ok" | "error" = "ok";
  let errorCode: string | null = null;
  let response: Response;

  const requestContentType = req.headers.get("content-type");
  const requestContentLength = req.headers.get("content-length");
  const requestBodyBytes = requestContentLength !== null ? Number(requestContentLength) : null;

  try {
    response = await def.handler(
      req,
      env,
      ctx,
      (sid) => {
        studentId = sid;
      },
      analytics
    );
  } catch (err) {
    outcome = "error";
    if (err instanceof AppError) {
      errorCode = err.code;
      response = failFromAppError(err);
    } else {
      errorCode = "SERVER_ERROR";
      console.error(`[router] unhandled error on ${path}`, err);
      response = fail("SERVER_ERROR", "Internal server error.", 500);
    }
  }

  const cf = (req as Request & { cf?: Record<string, unknown> }).cf;
  const responseContentType = response!.headers.get("content-type");
  const responseContentLength = response!.headers.get("content-length");
  const responseBodyBytes = responseContentLength !== null ? Number(responseContentLength) : null;

  ctx.waitUntil(
    (async () => {
      writeAnalyticsPoint(env, {
        path,
        routeClass: def.routeClass,
        studentId,
        outcome,
        errorCode,
        httpMethod: req.method,
        httpStatus: response!.status,
        colo: (cf?.colo as string) ?? null,
        tlsVersion: (cf?.tlsVersion as string) ?? null,
        httpProtocol: (cf?.httpProtocol as string) ?? null,
        asOrganization: (cf?.asOrganization as string) ?? null,
        cacheStatus: response!.headers.get("cf-cache-status"),
        requestContentType,
        responseContentType,
        idempotencyRepeat: analytics.idempotencyRepeat,
        rayId: req.headers.get("cf-ray"),
        queryString: sanitizeQueryStringForAnalytics(url.search),
        frappeMethodCalled: analytics.frappeMethodCalled,
        frappeCallCount: analytics.frappeCallCount > 0 ? analytics.frappeCallCount : null,
        durableObjectClass: analytics.durableObjectClass,
        requestBodyBytes,
        responseBodyBytes,
        rateLimitRemaining: analytics.rateLimitRemaining,
        turnBudgetUsed: analytics.turnBudgetUsed,
        isInternalCaller: false,
      });
    })()
  );

  return withCors(response!, origin);
}