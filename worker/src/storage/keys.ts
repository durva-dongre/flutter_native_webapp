/**
 * storage/keys.ts
 *
 * NEW OBJECT-KEY SHAPE (this revision):
 *   submissions/tapapp{submission_id}_{media_type}.{ext}
 *   e.g. submissions/tapapp0a193640eb_image.jpg
 *
 * Replaces the old shape (tapapp/{assignment_id}/{student_id}/{submission_id}.{ext}).
 * assignment_id/student_id are no longer embedded in the key at all — see the
 * project-level migration plan for the full rationale (removes the
 * assertObjectKeyMatches cross-check against assignment_id/student_id;
 * accepted trade-off, see plan §1 Option A). KeyFields/ParsedObjectKey keep
 * assignmentId/studentId/attempt as optional, accepted-but-unused fields so
 * every existing call site keeps compiling unchanged.
 *
 * media_type is now an explicit field in the key, resolved by the caller
 * (submissionHandlers.ts already knows submissionType before building the
 * key) instead of being re-derived from the extension by checking two
 * lookup tables against each other.
 *
 * ASSIGNMENT_ID_KEY_SEGMENT_MAX_LEN / sanitizeKeySegment's call inside
 * buildObjectKey are removed — there is no assignment_id segment left to
 * truncate. sanitizeKeySegment itself is kept exported (nothing else in
 * this file needs it anymore, but it's a small, self-contained utility and
 * removing it is not necessary for this change).
 */

import { invalidInput } from "../env";

export type SubmissionType = "image" | "video";

export const SUBMISSION_TYPES: readonly SubmissionType[] = ["image", "video"] as const;

export const EXT_FOR: Record<SubmissionType, string> = {
  image: "webp",
  video: "mp4",
};

export const CONTENT_TYPE_FOR: Record<SubmissionType, string> = {
  image: "image/webp",
  video: "video/mp4",
};

export interface AcceptedFormat {
  ext: string;
  contentType: string;
}

export const ACCEPTED_FORMATS_FOR: Record<SubmissionType, Readonly<Record<string, AcceptedFormat>>> = {
  image: {
    webp: { ext: "webp", contentType: "image/webp" },
    jpg: { ext: "jpg", contentType: "image/jpeg" },
    jpeg: { ext: "jpeg", contentType: "image/jpeg" },
    png: { ext: "png", contentType: "image/png" },
    heic: { ext: "heic", contentType: "image/heic" },
  },
  video: {
    mp4: { ext: "mp4", contentType: "video/mp4" },
    mov: { ext: "mov", contentType: "video/quicktime" },
    webm: { ext: "webm", contentType: "video/webm" },
    "3gp": { ext: "3gp", contentType: "video/3gpp" },
  },
};

export function resolveAcceptedFormat(submissionType: SubmissionType, formatHint: unknown): AcceptedFormat {
  if (formatHint === undefined || formatHint === null || formatHint === "") {
    return { ext: EXT_FOR[submissionType], contentType: CONTENT_TYPE_FOR[submissionType] };
  }
  if (typeof formatHint !== "string") {
    throw invalidInput("format must be a string");
  }
  const key = formatHint.trim().toLowerCase().replace(/^\./, "");
  const table = ACCEPTED_FORMATS_FOR[submissionType];
  const match = table[key];
  if (!match) {
    throw invalidInput(
      `format "${formatHint}" is not accepted for submission_type "${submissionType}" (accepted: ${Object.keys(table).join(", ")})`
    );
  }
  return match;
}

export function findAcceptedFormatByExt(submissionType: SubmissionType, ext: string): AcceptedFormat | null {
  const table = ACCEPTED_FORMATS_FOR[submissionType];
  const key = ext.trim().toLowerCase();
  return table[key] ?? null;
}

export const AUDIO_EXT = "mp3";
export const AUDIO_CONTENT_TYPE = "audio/mpeg";

export const FIELD_PATTERNS = {
  assignment_id: /^[A-Za-z0-9_ -]{3,80}$/,
  student_id: /^[A-Za-z0-9_-]{3,80}$/,
  submission_id: /^[a-z2-7]{6,16}$/,
} as const;

// Kept for any other importer (e.g. internalHandlers.ts previously used it
// for its own pattern string) — still a generally useful "make this safe to
// put in a URL path segment" utility, even though buildObjectKey no longer
// calls it itself (there is no assignment_id/student_id segment left to
// sanitize).
const KEY_SEGMENT_DISALLOWED_CHARS = /[^A-Za-z0-9_-]/g;

export function sanitizeKeySegment(value: string): string {
  return value.trim().replace(KEY_SEGMENT_DISALLOWED_CHARS, "-");
}

export interface KeyFields {
  submissionId: string;
  submissionType: SubmissionType;
  ext: string;
  /** No longer embedded in the key — kept for call-site compatibility
   *  (same pattern buildObjectKey's old `attempt` field used before it).
   *  Safe to pass or omit; buildObjectKey ignores both. */
  assignmentId?: string;
  studentId?: string;
  attempt?: number;
}

export function buildObjectKey(fields: KeyFields): string {
  return `submissions/tapapp${fields.submissionId}_${fields.submissionType}.${fields.ext}`;
}

export function mintSubmissionId(randomChars: number): string {
  const bytes = crypto.getRandomValues(new Uint8Array(randomChars));
  const alphabet = "abcdefghijklmnopqrstuvwxyz234567";
  let out = "";
  for (let i = 0; i < randomChars; i++) {
    out += alphabet[(bytes[i] as number) % alphabet.length];
  }
  return out;
}

export interface ParsedObjectKey {
  submissionId: string;
  submissionType: SubmissionType;
  ext: string;
  /** Kept as undefined for any caller that still destructures these from
   *  a parsed key (e.g. old assertObjectKeyMatches call sites) — the new
   *  key shape carries neither. */
  assignmentId?: undefined;
  studentId?: undefined;
  /** No longer recoverable from the key string — always 1. Callers needing
   *  the real attempt number must read it from Frappe's own
   *  submission_attempts counter, not from this field. */
  attempt: number;
}

const OBJECT_KEY_RE = /^submissions\/tapapp([a-z2-7]{6,16})_(image|video)\.([A-Za-z0-9]{1,10})$/;

export function parseObjectKey(objectKey: string): ParsedObjectKey {
  const m = OBJECT_KEY_RE.exec(objectKey);
  if (!m) throw invalidInput("object_key does not match the expected shape");
  const [, submissionId, submissionTypeRaw, extRaw] = m as unknown as [string, string, SubmissionType, string];
  return {
    submissionId,
    submissionType: submissionTypeRaw,
    ext: extRaw.toLowerCase(),
    attempt: 1,
  };
}

export interface AssertKeyFields {
  submissionId: string;
  submissionType: SubmissionType;
  ext: string;
}

/**
 * Rebuilds the expected key from server-known values and compares it to
 * the client-supplied candidate. The old version also compared
 * assignment_id/student_id embedded in the key, as defense-in-depth
 * against a student replaying an upload slot under a different
 * assignment_id. That check is removed along with those segments from the
 * key — see the migration plan's "Option A (accept the trade-off)": the
 * upload is still gated by the signed, per-(student, object_key) upload
 * token (storage/uploadToken.ts), and confirmUploaded still checks
 * size/content-type, so this is a narrow, deliberate trade-off, not an
 * oversight.
 */
export function assertObjectKeyMatches(candidate: string, expectedFields: AssertKeyFields): void {
  if (!FIELD_PATTERNS.submission_id.test(expectedFields.submissionId)) {
    throw invalidInput("submission_id is malformed");
  }
  const expected = buildObjectKey(expectedFields);
  if (candidate !== expected) {
    throw invalidInput("object_key does not match the key request_upload issued");
  }
}