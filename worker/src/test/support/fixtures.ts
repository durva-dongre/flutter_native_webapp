/**
 * test/support/fixtures.ts — every piece of deterministic, non-secret test
 * data the whole suite shares. No test file hand-rolls a secret, a token, or
 * a sample Frappe payload — it imports from here.
 *
 * NEVER real credentials. The RSA keypair below is generated at test-run time
 * via crypto.subtle (see rsaKeyGen.ts) rather than hand-typed, specifically to
 * avoid a prior incident where a hand-transcribed PEM literal was invalid DER
 * and broke every GCS/BQ-auth test with "Invalid PKCS8 input." Top-level await
 * is used so every existing `import { TEST_RSA_PRIVATE_KEY_PEM } from
 * '../support/fixtures'` call site keeps working unchanged.
 *
 * MASKED PHONE (this revision): FRAPPE_FIXTURES.getProfile now carries a
 * `phone` field — already masked for display (first 2 + last 2 digits, rest
 * asterisked), matching what tap_lms/shared/profile/student.py::
 * mask_phone_for_display actually produces and what
 * worker/src/handlers/profileHandlers.ts's ProfileResult type now declares.
 * This is a representative sample value only — the fixture carries no real
 * phone number, masked or otherwise.
 *
 * SCHOOL TOKEN HELPERS (this revision): makeSchoolToken / makeExpiredSchoolToken
 * added, mirroring makeStudentToken/makePhoneToken and
 * makeExpiredStudentToken/makeExpiredPhoneToken exactly — for
 * handlers/schoolHandlers.ts's school-login flow (resolve / find_class_by_code /
 * get_class_roster / search_students / confirm), which authenticates every
 * post-resolve call via a "school"-kind bearer token (see auth/middleware.ts's
 * requireSchoolToken and auth/sessionToken.ts's mintSchoolToken).
 */

import type { Env } from '../../env';
import type { ProfileScope } from '../../storage/profileScope';
import type { PromoteRow } from '../../db/gallery';
import {
  base32Decode,
  base32Encode,
  base64urlEncode,
  dashGroup,
  hmacSign,
  stripDashes,
} from '../../auth/hmac';
import { mintStudentToken, mintPhoneToken, mintSchoolToken } from '../../auth/sessionToken';
import { createMagicLinkV2, type ParsedDest } from '../../auth/magicLink';
import { mintUploadToken } from '../../storage/uploadToken';
import { mintScopeToken } from '../../storage/scopeToken';
import { DEFAULT_CONFIG } from '../../config/defaults';
import { getTestRsaKeypairPem } from './rsaKeyGen';

// ─────────────────────────────────────────────────────────────────────────
// Cryptographic fixtures
// ─────────────────────────────────────────────────────────────────────────

const _testKeypair = await getTestRsaKeypairPem();

/** Real, valid PKCS8 PEM — generated via crypto.subtle.generateKey +
 *  exportKey, never hand-typed. Not a real credential. */
export const TEST_RSA_PRIVATE_KEY_PEM = _testKeypair.privateKeyPem;

/** Real, valid SPKI PEM counterpart to TEST_RSA_PRIVATE_KEY_PEM, for tests
 *  that need to independently verify a signature produced with the private
 *  key (e.g. gcs.test.ts's V4 signature verification test). */
export const TEST_RSA_PUBLIC_KEY_PEM = _testKeypair.publicKeyPem;

export const TEST_SECRETS = {
  MAGIC_LINK_SECRET: 'test-magic-link-secret-do-not-use-in-prod-aaa111',
  PHONE_TOKEN_SECRET: 'test-phone-token-secret-do-not-use-in-prod-bbb222',
  STUDENT_TOKEN_SECRET: 'test-student-token-secret-do-not-use-in-prod-ccc333',
  SCHOOL_TOKEN_SECRET: 'test-school-token-secret-do-not-use-in-prod-fff666',
  GALLERY_SCOPE_TOKEN_SECRET: 'test-gallery-scope-secret-do-not-use-in-prod-ddd444',
  INTERNAL_API_SECRET: 'test-internal-api-secret-do-not-use-in-prod-eee555',
} as const;

// ─────────────────────────────────────────────────────────────────────────
// Env builder
// ─────────────────────────────────────────────────────────────────────────

export function baseEnv(overrides?: Partial<Env>): Env {
  const env = {
    ...TEST_SECRETS,

    FRAPPE_BASE_URL: 'https://frappe.test.internal',
    FRAPPE_API_KEY: 'test-frappe-key',
    FRAPPE_API_SECRET: 'test-frappe-secret',

    GCS_SERVICE_ACCOUNT_JSON: JSON.stringify({
      client_email: 'test-gcs@test.iam.gserviceaccount.com',
      private_key: TEST_RSA_PRIVATE_KEY_PEM,
    }),
    GCS_AUTHENTICATED_BUCKET: 'test-gcs-bucket',

    AI_PROVIDER_API_KEY: 'test-ai-key',
    AI_PROVIDER_BASE_URL: 'https://ai.test.internal',
    AI_PROVIDER_MODEL: 'test-model',

    BQ_SERVICE_ACCOUNT_JSON: JSON.stringify({
      client_email: 'test-bq@test.iam.gserviceaccount.com',
      private_key: TEST_RSA_PRIVATE_KEY_PEM,
    }),
    BQ_PROJECT_ID: 'test-project',
    BQ_DATASET: 'test_dataset',
    BQ_ENABLED: 'false',

    R2_ACCESS_KEY_ID: 'test-r2-access-key',
    R2_SECRET_ACCESS_KEY: 'test-r2-secret-key',
    R2_ACCOUNT_ID: 'test-account-id',
    R2_SUBMISSIONS_BUCKET_NAME: 'test-submissions-bucket',

    ENVIRONMENT: 'staging' as const,

    REQUEST_ANALYTICS: { writeDataPoint: () => {} } as unknown as AnalyticsEngineDataset,

    // DB / STUDENT_SESSION / CHAT_SESSION deliberately NOT set here — pulled
    // from the real Miniflare `env` by the caller and merged in.
  } as Env;

  return { ...env, ...overrides };
}

// ─────────────────────────────────────────────────────────────────────────
// Token-minting helpers — wrap the real production functions
// ─────────────────────────────────────────────────────────────────────────

export async function makeStudentToken(studentId: string, env: Env, ttlSeconds = 86400): Promise<string> {
  return mintStudentToken(studentId, env, ttlSeconds);
}

export async function makePhoneToken(phone: string, env: Env, ttlSeconds = 7776000): Promise<string> {
  return mintPhoneToken(phone, env, ttlSeconds);
}

/** Mirrors makeStudentToken/makePhoneToken exactly, for the school-login
 *  flow's own bearer token (see auth/sessionToken.ts::mintSchoolToken,
 *  auth/middleware.ts::requireSchoolToken). Default TTL (2592000s = 30
 *  days) matches token.ts's own documented default for
 *  Shared Settings.school_token_ttl_seconds. */
export async function makeSchoolToken(school: string, env: Env, ttlSeconds = 2592000): Promise<string> {
  return mintSchoolToken(school, env, ttlSeconds);
}

/** Hand-builds an expired student JWT by constructing claims directly and
 *  signing them, bypassing mintStudentToken's TTL-must-be-positive contract. */
export async function makeExpiredStudentToken(studentId: string, env: Env): Promise<string> {
  const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
  const encoder = new TextEncoder();
  const iat = Math.floor(Date.now() / 1000) - 1000;
  const exp = iat - 500; // already expired
  const claims = { typ: 'student', sid: studentId, iat, exp };
  const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
  const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
  const signingInput = `${headerB64}.${payloadB64}`;
  const sig = await hmacSign(env.STUDENT_TOKEN_SECRET, encoder.encode(signingInput));
  return `${signingInput}.${base64urlEncode(sig)}`;
}

export async function makeExpiredPhoneToken(phone: string, env: Env): Promise<string> {
  const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
  const encoder = new TextEncoder();
  const iat = Math.floor(Date.now() / 1000) - 1000;
  const exp = iat - 500;
  const claims = { typ: 'phone', phone, iat, exp };
  const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
  const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
  const signingInput = `${headerB64}.${payloadB64}`;
  const sig = await hmacSign(env.PHONE_TOKEN_SECRET, encoder.encode(signingInput));
  return `${signingInput}.${base64urlEncode(sig)}`;
}

/** Mirrors makeExpiredStudentToken/makeExpiredPhoneToken exactly, for the
 *  school-login flow's own bearer token. */
export async function makeExpiredSchoolToken(school: string, env: Env): Promise<string> {
  const JWT_HEADER_JSON = '{"alg":"HS256","typ":"JWT"}';
  const encoder = new TextEncoder();
  const iat = Math.floor(Date.now() / 1000) - 1000;
  const exp = iat - 500;
  const claims = { typ: 'school', school, iat, exp };
  const headerB64 = base64urlEncode(encoder.encode(JWT_HEADER_JSON));
  const payloadB64 = base64urlEncode(encoder.encode(JSON.stringify(claims)));
  const signingInput = `${headerB64}.${payloadB64}`;
  const sig = await hmacSign(env.SCHOOL_TOKEN_SECRET, encoder.encode(signingInput));
  return `${signingInput}.${base64urlEncode(sig)}`;
}

/** Hand-packs a magic link's raw bytes directly, with exp forced into the
 *  past — bypasses createMagicLinkV2's own TTL computation entirely. */
export async function makeExpiredMagicLink(
  env: Env,
  opts: { phone: string; destType?: 'home' | 'feedback' | 'submit' | 'later' | 'gallery'; destId?: string }
): Promise<string> {
  const DEST_TYPE_BYTE: Record<string, number> = { home: 0, feedback: 1, submit: 2, later: 3, gallery: 4 };
  const VERSION = 2;
  const NONCE_LEN = 8;
  const TAG_BYTES = 12;

  const destType = opts.destType ?? 'home';
  const idBytes = opts.destId ? new TextEncoder().encode(opts.destId) : new Uint8Array(0);

  const digits = opts.phone.replace(/\D/g, '').padStart(12, '0');
  const phoneBytes = new Uint8Array(6);
  for (let i = 0; i < 6; i++) {
    const hi = Number(digits[i * 2]);
    const lo = Number(digits[i * 2 + 1]);
    phoneBytes[i] = (hi << 4) | lo;
  }

  const exp = Math.floor(Date.now() / 1000) - 1000; // already expired
  const nonce = crypto.getRandomValues(new Uint8Array(NONCE_LEN));

  const HEADER_LEN = 1 + 1 + 4 + NONCE_LEN + 6;
  const bodyLen = HEADER_LEN + 1 + idBytes.length;
  const buf = new Uint8Array(bodyLen);
  const view = new DataView(buf.buffer);
  let offset = 0;
  buf[offset++] = VERSION;
  buf[offset++] = DEST_TYPE_BYTE[destType] as number;
  view.setUint32(offset, exp, false);
  offset += 4;
  buf.set(nonce, offset);
  offset += NONCE_LEN;
  buf.set(phoneBytes, offset);
  offset += 6;
  buf[offset++] = idBytes.length;
  buf.set(idBytes, offset);

  const tagFull = await hmacSign(env.MAGIC_LINK_SECRET, buf);
  const tag = tagFull.slice(0, TAG_BYTES);
  const combined = new Uint8Array(buf.length + tag.length);
  combined.set(buf, 0);
  combined.set(tag, buf.length);

  return dashGroup(base32Encode(combined));
}

/** Flips one base64url/base32 char in the signature/tag segment of a token
 *  or magic link, producing a syntactically valid but cryptographically
 *  invalid artifact. */
export async function makeTamperedToken(validToken: string): Promise<string> {
  const parts = validToken.split('.');
  const last = parts[parts.length - 1] as string;
  const chars = last.split('');
  const idx = chars.length - 1;
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
  const current = chars[idx] as string;
  let replacement = current;
  for (const c of alphabet) {
    if (c !== current) {
      replacement = c;
      break;
    }
  }
  chars[idx] = replacement;
  parts[parts.length - 1] = chars.join('');
  return parts.join('.');
}

/** Same idea, for a dash-grouped base32 magic-link code: flips one char in
 *  the last group (the tag).
 *
 *  Uses the SECOND-to-last character rather than the very last one: base32
 *  encoding of a byte string whose bit length isn't a multiple of 5 pads the
 *  final character with trailing zero bits that aren't "real" payload (see
 *  base32Encode/base32Decode in auth/hmac.ts). For a 33-byte magic-link body
 *  (264 bits = 52*5 + 4), the last of the 53 base32 characters carries only
 *  1 real bit plus 4 padding bits that base32Decode discards — so when that
 *  character happens to be 'A' (real nibble 0), swapping it to the next
 *  different alphabet character ('B') leaves the decoded bytes unchanged
 *  (both decode to the same real nibble), making the "tampered" code
 *  identical to the original ~1/16 of the time. The second-to-last
 *  character is always fully inside the tag with no padding ambiguity, so
 *  flipping it reliably changes the decoded tag bytes. */
export function makeTamperedMagicLinkCode(validCode: string): string {
  const stripped = stripDashes(validCode);
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const chars = stripped.split('');
  const idx = chars.length - 2;
  const current = chars[idx] as string;
  let replacement = current;
  for (const c of alphabet) {
    if (c !== current) {
      replacement = c;
      break;
    }
  }
  chars[idx] = replacement;
  return dashGroup(chars.join(''));
}

export async function makeUploadToken(
  payload: { studentId: string; objectKey: string },
  env: Env,
  ttlSeconds = 1800
): Promise<string> {
  return mintUploadToken(payload, ttlSeconds, env.MAGIC_LINK_SECRET);
}

export async function makeScopeToken(scope: ProfileScope, env: Env, ttlSeconds = 86400): Promise<string> {
  return mintScopeToken(scope, ttlSeconds, env.GALLERY_SCOPE_TOKEN_SECRET);
}

// ─────────────────────────────────────────────────────────────────────────
// Sample Frappe response bodies — one happy-path object per FRAPPE_METHODS entry
// ─────────────────────────────────────────────────────────────────────────

export const FRAPPE_FIXTURES = {
  redeemMagicLink: {
    students: [
      {
        student_id: 'STU-0001',
        name: 'Asha Patil',
        grade: '5',
        points: 870,
        gems: 12,
        current_learning_unit: 'LU-0089',
        completed_activities: ['video'],
        last_activity_type: 'video',
        state_id: 'MH',
        district_id: 'Pune',
        school_id: 'SCH-00123',
        state_name: 'Maharashtra',
        district_name: 'Pune',
        school_name: 'Zilla Parishad School',
        course_id: 'CAATA3',
        language: 'mr',
        updated_at: 1731920460,
      },
    ],
  },
  selectProfile: {
    student_id: 'STU-0002',
    name: 'Rohan Patil',
    grade: '6',
    points: 540,
    gems: 8,
    current_learning_unit: 'LU-0033',
    completed_activities: [],
    last_activity_type: null,
    state_id: 'MH',
    district_id: 'Pune',
    school_id: 'SCH-00123',
    state_name: 'Maharashtra',
    district_name: 'Pune',
    school_name: 'Zilla Parishad School',
    course_id: 'CAATA3',
    language: 'mr',
    updated_at: 1730768400,
  },
  getProfile: {
    student_id: 'STU-0001',
    name1: 'Asha Patil',
    gender: 'F',
    language: 'mr',
    grade: '5',
    course_id: 'CAATA3',
    state_id: 'MH',
    district_id: 'Pune',
    school_id: 'SCH-00123',
    state_name: 'Maharashtra',
    district_name: 'Pune',
    school_name: 'Zilla Parishad School',
    // NEW: already masked for display on the Frappe/shared side (first 2 +
    // last 2 digits, rest asterisked) — see
    // tap_lms/shared/profile/student.py::mask_phone_for_display. A
    // representative sample value only, not a real phone number.
    phone: '98******10',
  },
  submitVideoWatched: { points_awarded: 10, points_total: 870, updated_at: 1731920460 },
  submitQuiz: {
    quiz_id: 'QZ-0012',
    correct_count: 2,
    total_count: 2,
    points_awarded: 2,
    points_total: 1262,
    updated_at: 1731920520,
  },
  progressSync: {
    changed: true,
    updated_at: 1730768400,
    points: 1262,
    gems: 340,
    current_learning_unit: 'LU-0089',
    last_activity_type: null,
  },
  lastSubmission: { has_update: false, points: 1262, gems: 340 },
  checkAttemptCap: { attempt_number: 1, attempts_remaining: 1 },
  submitArtwork: {
    submission_id: 'SUB-0503',
    status: 'Pending',
    created_at: '2026-11-15T09:05:00+05:30',
    assignment_id_link: 'CAATA3-U01-A01',
    attempt_number: 1,
    attempts_remaining: 1,
    points_awarded: 25,
    points_total: 885,
    updated_at: 1731920700,
  },
  listSubmissions: { submissions: [], count: 0, total_count: 0, has_more: false },
  getSubmission: {
    submission_id: 'SUB-0503',
    assignment_id_link: 'CAATA3-U01-A01',
    status: 'Completed',
    result_status: 'Success - Original',
    attempt_number: 1,
    attempts_remaining: 1,
    updated_at: 1731920700,
  },
  getProfileScope: {
    state_id: 'MH',
    district_id: 'Pune',
    school_id: 'SCH-00123',
    grade: '5',
    assignment_id: 'CAATA3-U01-A01',
  },
  enrollEvent: { enrolled: true, already_enrolled: false },
  isEnrolled: { enrolled: true, last_activity_type: 'video', current_event_learning_unit: 'LU-0210' },
  // Sample happy-path bodies for the school-login flow (see
  // shared/auth/school/* and tap_app/api/school.py on the Frappe side, and
  // handlers/schoolHandlers.ts on the Worker side).
  resolveSchool: {
    school: 'SCH-00123',
    school_name: 'Zilla Parishad School',
  },
  findClassByCode: {
    class_id: 'K7M9Q',
    grade: '5',
    division: 'A',
    teacher_name: 'Meera Joshi',
    course_vertical_name: 'Coding',
  },
  getClassRoster: {
    roster: [{ student_id: 'STU-0001', name1: 'Asha Patil', phone_last2: '10' }],
  },
  searchStudents: {
    results: [{ student_id: 'STU-0001', display_name: 'Asha Patil' }],
    found_via: 'class_roster' as const,
  },
  confirmStudent: {
    student_id: 'STU-0001',
    name: 'Asha Patil',
    grade: '5',
    points: 870,
    gems: 12,
    current_learning_unit: 'LU-0089',
    completed_activities: ['video'],
    last_activity_type: 'video',
    state_id: 'MH',
    district_id: 'Pune',
    school_id: 'SCH-00123',
    state_name: 'Maharashtra',
    district_name: 'Pune',
    school_name: 'Zilla Parishad School',
    course_id: 'CAATA3',
    course_name: 'Coding',
    language: 'mr',
    updated_at: 1731920460,
  },
} as const;

// ─────────────────────────────────────────────────────────────────────────
// Gallery / D1 row builders
// ─────────────────────────────────────────────────────────────────────────

export function makeGalleryRow(overrides?: Partial<PromoteRow>): PromoteRow {
  return {
    academicYear: 2026,
    assignmentId: 'CAATA3-U01-A01',
    studentId: 'STU-0001',
    submissionId: 'k3f9a2b7x1',
    state: 'maharashtra',
    district: 'pune',
    school: 'sch-00123',
    grade: 5,
    mediaType: 'image',
    objectKey: 'tapapp/CAATA3-U01-A01/STU-0001/k3f9a2b7x1-1.webp',
    score: 10,
    promotedAt: 1730800000,
    ...overrides,
  };
}

// ─────────────────────────────────────────────────────────────────────────
// Internal-route helpers
// ─────────────────────────────────────────────────────────────────────────

export function internalHeaders(env: Env): Record<string, string> {
  return { 'X-Internal-Secret': env.INTERNAL_API_SECRET, 'content-type': 'application/json' };
}

// Re-export base32Decode for any test that wants to hand-pack/inspect bytes.
export { base32Decode, base32Encode, stripDashes, dashGroup };