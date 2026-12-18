/**
 * auth/middleware.ts — the Worker verifies every session token on every request that
 * carries one, before anything is forwarded to Frappe (Contract §1.1). studentId/
 * phone/school here always come from the verified token, never from the request
 * body — Contract §2's rule table: "Never student_id or phone in the JSON body."
 * This now extends to school_id for the school-login flow: a school id is read from
 * the verified "school" token's own claim, never trusted from the request body,
 * exactly as studentId and phone already were.
 *
 * requireSchoolToken (NEW) is the school-login flow's own gate, mirroring
 * requireStudentToken/requirePhoneToken exactly: it verifies a "school"-kind token
 * (minted once, by handlers/schoolHandlers.ts::resolve, after Frappe resolves the
 * school_id the student typed) and returns the resolved school id to the caller.
 * Every route after /auth/school/resolve (find_name_in_class, find_name_in_school,
 * confirm, register_new) goes through this instead of requireStudentToken, since
 * there is no student session yet at that point in the flow — the school token is
 * the only credential available until confirm/register_new succeeds and a real
 * student token is minted.
 *
 * Each of the three narrows with an `in` check and throws explicitly if the claims
 * shape doesn't match what was requested, instead of trusting an unchecked cast —
 * see auth/sessionToken.ts's own TokenClaims union for why this matters: the
 * verifier's internal branch logic guarantees the right shape for the requested
 * expectedKind today, but an unchecked cast gives no compile-time protection if that
 * internal logic ever changes (a reordered branch, or a fourth token kind added
 * later), and would silently produce e.g. `{ studentId: undefined }` at runtime
 * instead of a type error.
 */

import type { Env } from "../env";
import { unauthorized } from "../env";
import { verifySessionToken } from "./sessionToken";

function extractBearer(req: Request): string | null {
  const header = req.headers.get("Authorization");
  if (!header) return null;
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? (match[1] as string).trim() : null;
}

export async function requireStudentToken(req: Request, env: Env): Promise<{ studentId: string }> {
  const token = extractBearer(req);
  const claims = await verifySessionToken(token, "student", env);
  if (!("sid" in claims)) {
    throw unauthorized("token verified but did not carry student claims");
  }
  return { studentId: claims.sid };
}

export async function requirePhoneToken(req: Request, env: Env): Promise<{ phone: string }> {
  const token = extractBearer(req);
  const claims = await verifySessionToken(token, "phone", env);
  if (!("phone" in claims)) {
    throw unauthorized("token verified but did not carry phone claims");
  }
  return { phone: claims.phone };
}

/**
 * Verifies a "school"-kind bearer token and returns the resolved school id it
 * carries. Used by every /auth/school/* route except resolve itself (which mints
 * this token rather than requiring one) — see handlers/schoolHandlers.ts.
 */
export async function requireSchoolToken(req: Request, env: Env): Promise<{ school: string }> {
  const token = extractBearer(req);
  const claims = await verifySessionToken(token, "school", env);
  if (!("school" in claims)) {
    throw unauthorized("token verified but did not carry school claims");
  }
  return { school: claims.school };
}

export { extractBearer };