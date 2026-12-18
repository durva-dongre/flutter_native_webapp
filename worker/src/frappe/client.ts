/**
 * frappe/client.ts
 *
 * TEMPORARY DEBUG (remove once root cause of the unexplained SERVER_ERROR on
 * /progress/submit_video_watched is found): mapFrappeError's final fallback
 * branch — hit when Frappe returns a status that isn't 400/401/403/404/409/
 * >=500 — previously threw a bare serverError() with no information about
 * what Frappe actually sent back. That is exactly what an AppError with code
 * SERVER_ERROR and message "Internal server error" looks like on the wire,
 * and matches what wrangler tail showed: outcome "ok", no exceptions, no
 * logs, straight 500 — i.e. deliberately thrown via AppError, not a crash.
 * The fallback now captures the response status and raw body text (via
 * res.clone() so nothing downstream is affected) and includes them in the
 * thrown error's message, so the client-visible response tells us exactly
 * what Frappe returned instead of a generic phrase.
 *
 * Everything else in this file is unchanged from the previous revision:
 *  - 401 and 403 map to non-retryable unauthorized/forbidden, not a
 *    retryable UPSTREAM_ERROR.
 *  - Frappe's real `message` is forwarded as the client-visible message;
 *    Frappe's own error_code rides along separately as `subCode`.
 *  - The dead `417` branch stays removed.
 */

import {
  upstreamError, studentNotFound, notFound, conflict, invalidInput,
  serverError, unauthorized, forbidden,
} from "../env";

interface FrappeEnv {
  FRAPPE_BASE_URL: string;
  FRAPPE_API_KEY: string;
  FRAPPE_API_SECRET: string;
}

const FRAPPE_TIMEOUT_MS = 8000;

const RETRYABLE_READ_METHODS = new Set([
  "get_profile",
  "progress_sync",
  "last_submission",
  "check_attempt_cap",
  "list_submissions",
  "get_submission",
  "get_profile_scope",
  "is_enrolled",
]);

async function fetchWithTimeout(url: string, init: RequestInit, timeoutMs: number): Promise<Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(url, { ...init, signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}

interface FrappeErrorBody {
  error_code?: string;
  message?: string;
}

async function mapFrappeError(res: Response): Promise<never> {
  // Captured before attempting JSON parse, via res.clone(), so the original
  // response body stream is untouched for any other consumer and we still
  // have the raw text available for the debug fallback below even when
  // JSON.parse fails.
  let rawText = "";
  let body: FrappeErrorBody = {};
  try {
    rawText = await res.clone().text();
    body = JSON.parse(rawText) as FrappeErrorBody;
  } catch {
    // unparseable body -- fall through to a status-only mapping below,
    // rawText (if captured) is still available for the debug fallback.
  }
  const code = body.error_code ?? "";
  const message = body.message && body.message.trim() ? body.message : null;

  if (res.status === 404) {
    throw notFound(message ?? "The requested resource was not found.", code || undefined);
  }
  if (res.status === 409) {
    throw conflict(message ?? "This action has already reached its limit.", code || undefined);
  }
  if (res.status === 403) {
    // Real, permanent permission denial -- never "safe to retry".
    throw forbidden(message ?? "You do not have permission to do this.", code || undefined);
  }
  if (res.status === 401) {
    // Real, permanent auth failure -- never "safe to retry".
    throw unauthorized(message ?? "Authentication failed.", code || undefined);
  }
  if (res.status === 400) {
    if (code === "student_not_found") throw studentNotFound(message ?? undefined);
    throw invalidInput(message ?? "Invalid input.", code || undefined);
  }
  if (res.status >= 500) {
    throw upstreamError("Upstream service error — safe to retry.");
  }

  // TEMPORARY DEBUG: previously `throw serverError()` with no detail at all.
  // Surface Frappe's actual status + body so the client-visible error tells
  // us what's actually happening instead of a generic "Internal server
  // error". Remove this once the root cause is identified and handled with
  // a proper status branch (or confirmed to be a transient Frappe-side issue).
  throw serverError(
    `DEBUG: Frappe returned unhandled status ${res.status}. Body: ${rawText.slice(0, 800)}`
  );
}

function jitter(ms: number): number {
  return ms + Math.floor(Math.random() * 150);
}

export async function fetchFrappe<T = Record<string, unknown>>(
  env: FrappeEnv,
  method: string,
  params: Record<string, unknown>,
  opts: { timeoutMs?: number } = {}
): Promise<T> {
  const url = `${env.FRAPPE_BASE_URL}/api/method/${method}`;
  const timeoutMs = opts.timeoutMs ?? FRAPPE_TIMEOUT_MS;
  const methodName = method.split(".").pop() ?? method;
  const canRetry = RETRYABLE_READ_METHODS.has(methodName);
  const maxAttempts = canRetry ? 2 : 1;

  let lastNetworkError: unknown = null;
  for (let attempt = 0; attempt < maxAttempts; attempt++) {
    try {
      if (attempt > 0) await new Promise((r) => setTimeout(r, jitter(200)));

      const res = await fetchWithTimeout(
        url,
        {
          method: "POST",
          headers: {
            Authorization: `token ${env.FRAPPE_API_KEY}:${env.FRAPPE_API_SECRET}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(params),
        },
        timeoutMs
      );

      if (!res.ok) {
        if (res.status >= 500 && canRetry && attempt < maxAttempts - 1) continue;
        return mapFrappeError(res);
      }

      const json = (await res.json()) as { message?: T } | T;
      return (json as { message?: T }).message !== undefined ? (json as { message: T }).message : (json as T);
    } catch (err) {
      lastNetworkError = err;
      if (canRetry && attempt < maxAttempts - 1) continue;
    }
  }

  throw upstreamError(
    `Frappe call to ${method} failed: ${lastNetworkError instanceof Error ? lastNetworkError.message : "network error"}`
  );
}