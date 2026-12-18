/**
 * auth/sessionToken.ts — mints and verifies three session tokens:
 *   - STUDENT token, scoped to one student_id — minted after /auth/redeem (for every
 *     student in the roster, embedded directly in that student's own payload object),
 *     /auth/select_profile (fallback path, for whichever student the app switches to
 *     when its cached student token is gone), or /auth/school/confirm and
 *     /auth/school/register_new (the school-login flow's own post-confirm session —
 *     see handlers/schoolHandlers.ts).
 *   - PHONE token, scoped to one phone number — minted on every /auth/redeem, so the
 *     app can always call /auth/select_profile as a fallback to re-derive a student
 *     token for any student on the phone, regardless of how many there are.
 *   - SCHOOL token (NEW), scoped to one resolved school id — minted on
 *     /auth/school/resolve, the school-login flow's entry point. Short-TTL,
 *     pre-confirm credential: the app presents it as a Bearer token on every
 *     subsequent school-login call (find_name_in_class, find_name_in_school,
 *     confirm, register_new) until a real student session token replaces it.
 *
 * All three kinds are minted and verified entirely in the Worker — Frappe never
 * mints or checks a token for any of them. This is a deliberate consolidation: the
 * school-login flow's Frappe-side design (shared/auth/school/token.py) originally
 * minted its own separate PyJWT-signed tokens, which would have meant two different
 * signing schemes with two different secrets living in two different services for
 * what is, from the app's point of view, the exact same kind of credential (a bearer
 * JWT gating a Worker route). Routing every token through this one file means:
 *   - one signing/verification implementation to audit, not two,
 *   - the Worker never has to trust a token it didn't itself sign,
 *   - Frappe's own school.py handlers shrink to plain data functions (resolve the
 *     school row, list classes, search names, join/create a student) with zero
 *     auth/token concerns of their own — see handlers/schoolHandlers.ts, which is
 *     the only place in this codebase that mints or verifies a "school" token.
 *
 * Tokens are fixed-TTL, minted once (ConfigSchema.STUDENT_TOKEN_TTL_SECONDS /
 * PHONE_TOKEN_TTL_SECONDS / SCHOOL_TOKEN_TTL_SECONDS) and nothing extends it on
 * subsequent calls — there is no refreshed_token anywhere in the response surface
 * (Contract §4.5). When a student token expires or the app's local cache of it is
 * cleared, the app re-derives one via /auth/select_profile using its still-valid
 * phone token; when a school token expires mid-flow, the app simply calls
 * /auth/school/resolve again.
 *
 * FORMAT — standard JWT (header.payload.signature, base64url JSON, HS256), NOT the
 * custom binary-packed-then-base32-dashed shape magic links use (auth/magicLink.ts).
 * This is a deliberate split:
 *   - Magic links (auth/magicLink.ts) stay a compact, dash-grouped base32 string —
 *     meant to be typed/read/shared as a short code, so byte-density matters.
 *   - Session tokens (this file) are carried in an Authorization header and consumed
 *     only by code (the app, never a human), so there's no benefit to a dense custom
 *     encoding — a normal JWT is simpler to inspect, log, and debug, and every claim
 *     (typ, sid/phone/school, iat, exp) is visible without writing a custom decoder.
 *
 * The JWT's own "exp" claim (seconds since epoch, per RFC 7519) is what verification
 * checks — not a custom binary expiry field. There is still no "used"/nonce tracking:
 * the same token verifies identically on every call until its own exp passes, exactly
 * as before.
 *
 * Header is always the fixed, literal JSON {"alg":"HS256","typ":"JWT"} — verification
 * re-derives and compares the encoded header rather than trusting whatever header the
 * token carries, so a token can never select its own algorithm (this also closes the
 * classic "alg: none" JWT confusion attack by construction: there is only ever one
 * algorithm, and it is never read from the token itself).
 *
 * SECRETS — each kind is signed with its own, independent secret
 * (STUDENT_TOKEN_SECRET / PHONE_TOKEN_SECRET / SCHOOL_TOKEN_SECRET): a token forged
 * or leaked under one kind's secret can never be replayed as another kind, even if an
 * attacker also controls the claims payload, because secretFor() is chosen from
 * expectedKind — the route's own requirement — never from anything read off the
 * still-unverified token (see verifySessionToken's own comment on this below).
 */

import { unauthorized, invalidInput } from "../env";
import { base64urlEncode, base64urlDecode, hmacSign, hmacVerify } from "./hmac";
import { nowSeconds } from "../util/time";

export type TokenKind = "student" | "phone" | "school";

export interface StudentTokenClaims {
  sid: string;
}
export interface PhoneTokenClaims {
  phone: string;
}
export interface SchoolTokenClaims {
  school: string;
}
export type TokenClaims = StudentTokenClaims | PhoneTokenClaims | SchoolTokenClaims;

interface TokenSecrets {
  STUDENT_TOKEN_SECRET: string;
  PHONE_TOKEN_SECRET: string;
  SCHOOL_TOKEN_SECRET: string;
}

/** The one, fixed JWT header this codebase ever issues or accepts — see module
 *  docblock for why this is a hardcoded literal rather than read from the token. */
const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';

function secretFor(kind: TokenKind, env: TokenSecrets): string {
  if (kind === "student") return env.STUDENT_TOKEN_SECRET;
  if (kind === "phone") return env.PHONE_TOKEN_SECRET;
  return env.SCHOOL_TOKEN_SECRET;
}

interface RawClaims {
  typ: TokenKind;
  sid?: string;
  phone?: string;
  school?: string;
  iat: number;
  exp: number;
}

async function mintToken(kind: TokenKind, subject: string, secret: string, ttlSeconds: number): Promise<string> {
  const iat = nowSeconds();
  const exp = iat + ttlSeconds;

  let claims: RawClaims;
  if (kind === "student") {
    claims = { typ: "student", sid: subject, iat, exp };
  } else if (kind === "phone") {
    claims = { typ: "phone", phone: subject, iat, exp };
  } else {
    claims = { typ: "school", school: subject, iat, exp };
  }

  const encoder = new TextEncoder();
  const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
  const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
  const signingInput = `${headerB64}.${payloadB64}`;

  const signature = await hmacSign(secret, encoder.encode(signingInput));
  const signatureB64 = base64urlEncode(signature);

  return `${signingInput}.${signatureB64}`;
}

/** Fixed-TTL mint — ttlSeconds is required (caller passes cfg.STUDENT_TOKEN_TTL_SECONDS). */
export async function mintStudentToken(studentId: string, env: TokenSecrets, ttlSeconds: number): Promise<string> {
  return mintToken("student", studentId, secretFor("student", env), ttlSeconds);
}

/** Fixed-TTL mint — ttlSeconds is required (caller passes cfg.PHONE_TOKEN_TTL_SECONDS). */
export async function mintPhoneToken(phone: string, env: TokenSecrets, ttlSeconds: number): Promise<string> {
  return mintToken("phone", phone, secretFor("phone", env), ttlSeconds);
}

/**
 * Fixed-TTL mint — ttlSeconds is required (caller passes
 * cfg.SCHOOL_TOKEN_TTL_SECONDS). Minted exactly once, by
 * handlers/schoolHandlers.ts::resolve, after Frappe resolves the school_id the
 * student typed into a real School row. Carries only the resolved school's own id
 * (never anything the student typed verbatim) — every downstream school-login call
 * trusts this claim instead of re-validating school_id against Frappe on every hop.
 */
export async function mintSchoolToken(school: string, env: TokenSecrets, ttlSeconds: number): Promise<string> {
  return mintToken("school", school, secretFor("school", env), ttlSeconds);
}

/**
 * Verifies a JWT-shaped session token: splits on ".", recomputes the expected
 * signature over "header.payload" using the kind-appropriate secret, compares it
 * constant-time against the token's own signature segment, then checks typ and exp.
 *
 * The header is NEVER read to decide the algorithm or re-derived from the token's own
 * bytes for signing — it is only ever compared, byte-for-byte (via the recomputed
 * headerB64 baked from the fixed JWT_HEADER_JSON constant), against what the token
 * actually carries. A token whose header segment doesn't decode to exactly
 * JWT_HEADER_JSON fails verification outright, before the signature is even checked —
 * this is what prevents an attacker from asking the verifier to use a different
 * algorithm (e.g. "alg":"none") than the one this code always signs with.
 */
export async function verifySessionToken(
  token: string | null,
  expectedKind: TokenKind,
  env: TokenSecrets
): Promise<TokenClaims> {
  if (!token) throw unauthorized("missing bearer token");

  const trimmed = token.trim();
  const parts = trimmed.split(".");
  if (parts.length !== 3) throw unauthorized("token is not in the expected format");
  const [headerB64, payloadB64, signatureB64] = parts as [string, string, string];

  const encoder = new TextEncoder();
  const expectedHeaderB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
  if (headerB64 !== expectedHeaderB64) {
    throw unauthorized("token header is not recognized");
  }

  // Secret selection must happen based on expectedKind (the route's own
  // requirement), not on anything read from the still-unverified token — otherwise a
  // token forged/signed under one kind's secret could claim to be another kind and
  // get verified against the wrong secret. This is exactly as true for the new
  // "school" kind as it already was for "student"/"phone".
  const secret = secretFor(expectedKind, env);

  let signatureBytes: Uint8Array;
  try {
    signatureBytes = base64urlDecode(signatureB64);
  } catch {
    throw unauthorized("token signature could not be decoded");
  }

  const signingInput = `${headerB64}.${payloadB64}`;
  const verified = await hmacVerify(secret, encoder.encode(signingInput), signatureBytes);
  if (!verified) {
    throw unauthorized("token signature does not verify");
  }

  let claims: RawClaims;
  try {
    claims = JSON.parse(new TextDecoder().decode(base64urlDecode(payloadB64))) as RawClaims;
  } catch {
    throw unauthorized("token payload could not be decoded");
  }

  if (claims.typ !== expectedKind) throw unauthorized("token kind does not match this route");
  if (typeof claims.exp !== "number" || claims.exp < nowSeconds()) throw unauthorized("token has expired");

  if (expectedKind === "student") {
    if (!claims.sid) throw invalidInput("token missing sid claim");
    return { sid: claims.sid };
  }
  if (expectedKind === "phone") {
    if (!claims.phone) throw invalidInput("token missing phone claim");
    return { phone: claims.phone };
  }
  if (!claims.school) throw invalidInput("token missing school claim");
  return { school: claims.school };
}