/**
 * storage/uploadToken.ts — authorizes one proxied upload PUT for one exact
 * object_key, for one student, within a short expiry window.
 *
 * WHY THIS EXISTS: the signed GCS/R2 upload URL used to be handed straight to
 * the browser, which PUT the file bytes directly to storage.googleapis.com.
 * That cross-origin PUT's *response* gets blocked by the browser whenever the
 * bucket has no CORS policy (see storage/gcs.ts docblock and the incident this
 * fixes). The fix moves the actual GCS PUT server-side: the Worker signs this
 * token instead of (handing out) a raw GCS URL, the browser PUTs its bytes to
 * the WORKER's own origin (which already emits its own CORS headers via
 * router.ts), and the Worker does the GCS PUT itself, invisibly, as a
 * server-to-server call that is never subject to browser CORS at all.
 *
 * The Flutter client's upload() method sends this PUT with a bare Dio()
 * carrying only `slot.headers` — deliberately no Authorization bearer header
 * (see submission_repository.dart's own comment: "correctly avoids sending
 * the bearer token to GCS"). Since that behavior must not change, this token
 * is embedded in the URL itself and verified independently of the normal
 * requireStudentToken() bearer-token middleware.
 *
 * Format: base64url(JSON payload) + "." + base64url(HMAC-SHA256 signature),
 * the same two-part construction storage/scopeToken.ts already uses — kept
 * consistent with that file rather than inventing a third token shape.
 */

import { base64urlDecode, base64urlEncode, hmacSign, hmacVerify } from "../auth/hmac";
import { nowSeconds } from "../util/time";

export interface UploadTokenPayload {
  studentId: string;
  objectKey: string;
  exp: number;
}

export async function mintUploadToken(
  payload: Omit<UploadTokenPayload, "exp">,
  ttlSeconds: number,
  secret: string
): Promise<string> {
  const full: UploadTokenPayload = { ...payload, exp: nowSeconds() + ttlSeconds };
  const encoder = new TextEncoder();
  const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(full)));
  const sig = await hmacSign(secret, encoder.encode(payloadB64));
  return `${payloadB64}.${base64urlEncode(sig)}`;
}

/** Null on anything malformed/expired — caller treats this exactly like "not
 *  authorized", never a distinct error path, matching storage/scopeToken.ts's
 *  own convention. */
export async function verifyUploadToken(
  token: string | null | undefined,
  secret: string
): Promise<UploadTokenPayload | null> {
  if (!token) return null;
  const parts = token.split(".");
  if (parts.length !== 2) return null;
  const [payloadB64, sigB64] = parts as [string, string];
  try {
    const sig = base64urlDecode(sigB64);
    const verified = await hmacVerify(secret, new TextEncoder().encode(payloadB64), sig);
    if (!verified) return null;
    const payload = JSON.parse(new TextDecoder().decode(base64urlDecode(payloadB64))) as UploadTokenPayload;
    if (typeof payload.exp !== "number" || payload.exp < nowSeconds()) return null;
    if (typeof payload.studentId !== "string" || typeof payload.objectKey !== "string") return null;
    return payload;
  } catch {
    return null;
  }
}