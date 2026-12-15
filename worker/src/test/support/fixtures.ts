/**
 * test/fixtures.ts — every piece of deterministic, non-secret test data the
 * whole suite shares. No test file hand-rolls a secret, a token, or a sample
 * Frappe payload — it imports from here.
 *
 * NEVER real credentials. The RSA keypair below is generated solely for this
 * test suite via:
 *   openssl genrsa -out test_key.pem 2048
 *   openssl pkcs8 -topk8 -nocrypt -in test_key.pem -out test_key_pkcs8.pem
 */

import type { Env } from '../../src/env';
import type { ProfileScope } from '../../src/storage/profileScope';
import type { PromoteRow } from '../../src/db/gallery';
import {
  base32Decode,
  base32Encode,
  base64urlEncode,
  dashGroup,
  hmacSign,
  stripDashes,
} from '../../src/auth/hmac';
import { mintStudentToken, mintPhoneToken } from '../../src/auth/sessionToken';
import { createMagicLinkV2, type ParsedDest } from '../../src/auth/magicLink';
import { mintUploadToken } from '../../src/storage/uploadToken';
import { mintScopeToken } from '../../src/storage/scopeToken';
import { DEFAULT_CONFIG } from '../../src/config/defaults';

// ─────────────────────────────────────────────────────────────────────────
// Cryptographic fixtures
// ─────────────────────────────────────────────────────────────────────────

// Test-only 2048-bit RSA keypair (PKCS8). Not a real credential.
export const TEST_RSA_PRIVATE_KEY_PEM = `-----BEGIN PRIVATE KEY-----
MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC7VJTUt9Us8cKj
MzEfYyjiWA4R4/M2bS1GB4t7NXp98C3SC6dVMvDuictGeurT8jNbvJZHtCSuYEvu
NMoSfm76oqFvAp8Gy0iz5sxjZmSnXyCdPEovGhLa0VzMaQ8s+CLOyS56YyCFGeJZ
qgtzJ6GR3eqoYSW9b9UMvkBpZODSctWSNGj3P7jRFDO5VoTwCQAWbFnOjDfH5Ulg
p2PKSQnSJP3AJLQNFNe7br1XbrhV//eO+t51mIpGSDCUv3E0DDFcWDTH9cXDTTlR
ZVEiR2BwpZOOkE/Z0/BVnhZYL71oZV34bKgHKFDLJpfWSNFNxZ/Tbc1Qb+oLHLXy
EF6SLBnXAgMBAAECggEAZ0HwI5oXx6W6rk8CoLh4GrSB1gxXK1V52JmR5/GlJZx5
t+KT9kjfNQcY+qS1+Pk7nhR7kkmTzVpO8XRclUJzZZyRnN+gqz4ml0u/E6YQX3z+
QGfsyffeJfK9iOlvOnVR0UZk3H1LW+WlJ/c+XqV8YU4o/e4C4sPzGnTqk5h4P1cL
rz/16c7ZPvQxNo5HeTmJQyh4NeEFK0QyYFvC9+ftV1C0lXXewV7X6qnTnXJ6g86T
nVj4svGp2zGhLD1mB2wLFx/nXDPlT5a8gGZG1WhsXwuP53bQnA64QHv6TQzN8bqb
tD6b7DUxX5ZpuX6VlCj8eYeZ4w+4a3PbVYLwZzZhIQKBgQDqp6EkfCXXRYhPrZ9/
kz7x7Ckwr7g3Vn3ReOBQ7EjH7Hq6x3Z4CZk3M+2wJvX6/7sDKUC0nYVQr68Fy2sl
5+oQdQ2RXnF/WnIuwjx7mz+fzj5Kv7TGZf1BrknV+qXeoHk8NjxnIbWnl3Mq0IhX
PEVfxLGmFFhXcN+CftzgXxLYmQKBgQDMfxpC+2fQ9Dg5Mn0wJnflhP6KQHHJZvUb
FIoasLA4DEP0wgu4R2r0FQmTHhf6ApNqoXQyFzrE4QwPz3wl5gZMPHybZJRN3Hcf
zHuPp7PeVz3qIOT1DJHkYW9Bq87a89/sFSYbvP8fXzXBzK13TLb4VC4ETgDG13mu
0ivxxGDqNwKBgEqjg5RqGqGYSBuyxMB+1eWsRG/8H4jCA/VBQW1m+vn+Y1vH7GCv
GGuRp2nFi4+LEdmR0qVTkFQwX2pnR+ozuXQTL1ePLXbMOQn7cT2wC0yzkNaJx/wa
pBxGKDxoKZwyKvzFEMzVj7mT2zPTlZCk6n13KC0Sz04ERx7fzvJHIKixAoGAbcVG
HhqA+4uG0XKpdbwQXrCHUEhKUHszr6X+UgazzSS2AlAwvzhR2qFjK1wO29LG0U07
h6CExnALqJCgFvJkv93ir2Fb+RGpKqQmNq0ZQu0kcDVqs+9vYnbJT4Wj5i8n6bxT
UAhbS6zmcwEm2tYgIQecbZXz+Uo7JqXz9+Z1GHECgYEAwx4nC+/ug1BZ1UJk5F58
GJKg1SxH0VkT7RLDQ5CZj4ByXRnKx+GuPEoNfI58V/pDzSgXBHeGRO+9d75MaOHm
6xFjNPZwI0NWbCN5pTYFm1OUbk+AkaWAjAZCZGnYpEFfp7p0f9I8zp5J5VgmJEM0
0s+Vvb/LUeaSRPhCeYx0a7Q=
-----END PRIVATE KEY-----`;

export const TEST_RSA_PUBLIC_KEY_PEM = `-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAu1SU1LfVLPHCozMxH2Mo
4lgOEePzNm0tRgeLezV6ffAt0gunVTLw7onLRnrq0/IzW7yWR7QkrmBL7jTKEn5u
+qKhbwKfBstIs+bMY2Zkp18gnTxKLxoS2tFczGkPLPgizskuemMghRniWaoLcyeh
kd3qqGElvW/VDL5AaWTg0nLVkjRo9z+40RQzuVaE8AkAFmxZzow3x+VJYKdjykkJ
0iT9wCS0DRTXu269V264Vf/3jvredZiKRkgwlL9xNAwxXFg0x/XFw005UWVRIkdg
cKWTjpBP2dPwVZ4WWC+9aGVd+GyoByhQyyaX1kjRTcWf023NUG/qCxy18hBekiwZ
1wIDAQAB
-----END PUBLIC KEY-----`;

export const TEST_SECRETS = {
  MAGIC_LINK_SECRET: 'test-magic-link-secret-do-not-use-in-prod-aaa111',
  PHONE_TOKEN_SECRET: 'test-phone-token-secret-do-not-use-in-prod-bbb222',
  STUDENT_TOKEN_SECRET: 'test-student-token-secret-do-not-use-in-prod-ccc333',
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

export async function makeMagicLink(
  env: Env,
  opts: {
    phone: string;
    destType?: 'home' | 'feedback' | 'submit' | 'later' | 'gallery';
    destId?: string;
    ttlSeconds?: number;
  }
): Promise<string> {
  const dest: ParsedDest | undefined =
    opts.destType && opts.destType !== 'home' ? { type: opts.destType, id: opts.destId } : undefined;
  return createMagicLinkV2(env.MAGIC_LINK_SECRET, DEFAULT_CONFIG, { phone: opts.phone, dest });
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
 *  the last group (the tag). */
export function makeTamperedMagicLinkCode(validCode: string): string {
  const stripped = stripDashes(validCode);
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const chars = stripped.split('');
  const idx = chars.length - 1;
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
