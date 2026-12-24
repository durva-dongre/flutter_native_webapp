/**
 * handlers/schoolHandlers.ts
 *
 * REVISION (this change) — class codes are now 5 characters, drawn from
 * an alphabet that excludes visually ambiguous characters (0/O, 1/I),
 * matching tap_lms/tap_lms/doctype/class/class.py's own ALPHABET/
 * CLASS_ID_LENGTH. CLASS_ID_PATTERN (new) validates a client-typed
 * class_id against this shape BEFORE it is ever forwarded to Frappe —
 * same reasoning as auth/magicLink.ts's own ID_PATTERN: fail fast and
 * explicitly on a malformed id, rather than forwarding something that
 * can never match any class and letting Frappe's own not-found error
 * be the only signal. Applied to findClassByCode, getClassRoster,
 * searchStudents, and confirm — every handler in this file that takes
 * a class_id from the request body.
 *
 * PRIOR REVISION — resolve() no longer returns a class list.
 * ResolveFrappeResult dropped its `classes: ClassListEntry[]` field (and the
 * now-unused ClassListEntry interface is removed), and the handler no longer
 * includes `classes` in its response. There is no schoolwide "pick your
 * class" screen any more: every class is found by the student/device typing
 * a class code via findClassByCode, which is unaffected by this change (it
 * already resolves and re-validates a code against `school` on its own,
 * independent of anything resolve() used to return).
 *
 * `grade` for searchStudents (added in the prior revision) is still sourced
 * from wherever the frontend already has it after findClassByCode resolves
 * the class (findClassByCode's own response carries `grade`), not from
 * resolve() — resolve() never carried grade for any individual class even
 * before this change, only a schoolwide list of them.
 *
 * PRIOR REVISION — added searchStudents, wired to FRAPPE_METHODS.searchStudents
 * → Frappe's search_students(school, class_id, grade, name_query). This is
 * the single search-box endpoint: searches class_id's own roster by name
 * first, and only if that finds nothing, falls back to a school+grade search
 * that excludes students already on another active class this academic year.
 * Returns {results, found_via} — the frontend passes found_via straight back
 * into confirm() unchanged, exactly as it already does with the found_via it
 * gets from getClassRoster's plain list.
 *
 * Everything else below (findClassByCode / getClassRoster / confirm) is
 * unchanged — see the prior revision's own docblock for the full v3 rewrite
 * notes.
 */

import type { Env } from "../env";
import { invalidInput } from "../env";
import { ok } from "../util/errors";
import { enforceRateLimit } from "../util/rateLimit";
import { fetchFrappe } from "../frappe/client";
import { FRAPPE_METHODS } from "../frappe/mapRequest";
import { requireSchoolToken } from "../auth/middleware";
import { mintSchoolToken, mintStudentToken } from "../auth/sessionToken";
import { collectTelemetry } from "../telemetry/collector";
import { config } from "../config/index";
import { tierInfo } from "../constants/pointTiers";
import type { RequestAnalyticsContext } from "../router";
import type { LastActivityType } from "./authHandlers";

const ROUTE_RESOLVE = "/auth/school/resolve";
const ROUTE_FIND_CLASS_BY_CODE = "/auth/school/find_class_by_code";
const ROUTE_GET_CLASS_ROSTER = "/auth/school/get_class_roster";
const ROUTE_SEARCH_STUDENTS = "/auth/school/search_students";
const ROUTE_CONFIRM = "/auth/school/confirm";

// Matches tap_lms/tap_lms/doctype/class/class.py's own ALPHABET/
// CLASS_ID_LENGTH exactly: 5 characters, uppercase A-Z and digits 0-9,
// with 0/O and 1/I excluded (visually ambiguous when typed by hand).
// Validated here, before any class_id reaches Frappe, same pattern as
// auth/magicLink.ts's ID_PATTERN — fail fast and explicitly on a
// malformed code instead of forwarding something that can never match
// any class.
const CLASS_ID_PATTERN = /^[A-HJ-NP-Z2-9]{5}$/;

function assertValidClassId(classId: string): void {
  if (!CLASS_ID_PATTERN.test(classId)) {
    throw invalidInput("class_id is not a valid class code");
  }
}

interface ResolveBody {
  school_id?: string;
  _t?: unknown;
}

/** Matches resolve()'s return shape (tap_lms/tap_app/api/school.py) as of this
 *  revision — NO class list any more. Every class is now found by the
 *  student/device typing a class code via findClassByCode; there is no
 *  "pick from a schoolwide list" screen. */
interface ResolveFrappeResult {
  school: string;
  school_name: string;
}

async function resolve(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const cfg = config(env, env as unknown as Record<string, string>, ctx);

  const ip = req.headers.get("CF-Connecting-IP") ?? "unknown";
  await enforceRateLimit(env, `ip:${ip}`, "auth", ROUTE_RESOLVE, analytics, ctx);

  const body = (await req.json().catch(() => ({}))) as ResolveBody;
  if (!body.school_id || typeof body.school_id !== "string" || !body.school_id.trim()) {
    throw invalidInput("school_id missing");
  }

  const frappeResult = await fetchFrappe<ResolveFrappeResult>(env, FRAPPE_METHODS.resolveSchool, {
    school_id: body.school_id,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.resolveSchool);

  const resolvedSchoolId = frappeResult.school ?? body.school_id;

  const schoolToken = await mintSchoolToken(resolvedSchoolId, env, cfg.SCHOOL_TOKEN_TTL_SECONDS);

  ctx.waitUntil(collectTelemetry(env, `school:${resolvedSchoolId}`, body._t).catch(() => {}));

  return ok({
    school_token: schoolToken,
    school_name: frappeResult.school_name,
    expires_in: cfg.SCHOOL_TOKEN_TTL_SECONDS,
  });
}

interface FindClassByCodeBody {
  class_id?: string;
  _t?: unknown;
}

/** Matches find_class_by_code's return shape (tap_lms/shared/auth/school/
 *  school.py). teacher_name/course_vertical_name can be null — no teacher
 *  assigned / no course vertical set on the class — same optional fields on
 *  Class that the (now-removed) schoolwide class list used to carry. */
interface FindClassByCodeFrappeResult {
  class_id: string;
  grade: string;
  division: string;
  teacher_name: string | null;
  course_vertical_name: string | null;
}

async function findClassByCode(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_FIND_CLASS_BY_CODE, analytics, ctx);

  const body = (await req.json().catch(() => ({}))) as FindClassByCodeBody;
  if (!body.class_id || typeof body.class_id !== "string" || !body.class_id.trim()) {
    throw invalidInput("class_id missing");
  }
  assertValidClassId(body.class_id.trim());

  const result = await fetchFrappe<FindClassByCodeFrappeResult>(env, FRAPPE_METHODS.findClassByCode, {
    school,
    class_id: body.class_id,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.findClassByCode);

  ctx.waitUntil(collectTelemetry(env, `school:${school}`, body._t).catch(() => {}));

  return ok({
    class_id: result.class_id,
    grade: result.grade,
    division: result.division,
    teacher_name: result.teacher_name,
    course_vertical_name: result.course_vertical_name,
  });
}

interface GetClassRosterBody {
  class_id?: string;
  _t?: unknown;
}

/** One flat roster row — matches roster.get_class_roster_denormalized's return
 *  shape exactly (tap_lms/shared/auth/school/roster.py). No fuzzy search, no
 *  normalization: the frontend matches a typed name + last-2-phone-digits against
 *  this list client-side and picks a student_id from it. */
interface RosterEntry {
  student_id: string;
  name1: string;
  phone_last2: string;
}

interface GetClassRosterFrappeResult {
  roster: RosterEntry[];
}

async function getClassRoster(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_GET_CLASS_ROSTER, analytics, ctx);

  const body = (await req.json().catch(() => ({}))) as GetClassRosterBody;
  if (!body.class_id || typeof body.class_id !== "string" || !body.class_id.trim()) {
    throw invalidInput("class_id missing");
  }
  assertValidClassId(body.class_id.trim());

  const result = await fetchFrappe<GetClassRosterFrappeResult>(env, FRAPPE_METHODS.getClassRoster, {
    school,
    class_id: body.class_id,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.getClassRoster);

  ctx.waitUntil(collectTelemetry(env, `school:${school}`, body._t).catch(() => {}));

  return ok({ roster: result.roster });
}

interface SearchStudentsBody {
  class_id?: string;
  grade?: string;
  name_query?: string;
  _t?: unknown;
}

/** A single search result row — same {student_id, display_name} shape whether it
 *  came from the class-roster step or the school-wide fallback step (matches
 *  roster.find_name_in_class / roster.search_across_school's shared return
 *  shape in tap_lms/shared/auth/school/roster.py). */
interface SearchResultEntry {
  student_id: string;
  display_name: string;
}

/** Matches roster.search_students' return shape exactly. found_via tells the
 *  frontend which value to pass back into confirm() once the user picks a
 *  result — no separate client-side bookkeeping needed. */
interface SearchStudentsFrappeResult {
  results: SearchResultEntry[];
  found_via: "class_roster" | "school_search";
}

async function searchStudents(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_SEARCH_STUDENTS, analytics, ctx);

  const body = (await req.json().catch(() => ({}))) as SearchStudentsBody;
  if (!body.class_id || typeof body.class_id !== "string" || !body.class_id.trim()) {
    throw invalidInput("class_id missing");
  }
  assertValidClassId(body.class_id.trim());
  if (!body.grade || typeof body.grade !== "string" || !body.grade.trim()) {
    throw invalidInput("grade missing");
  }
  if (!body.name_query || typeof body.name_query !== "string" || !body.name_query.trim()) {
    throw invalidInput("name_query missing");
  }

  const result = await fetchFrappe<SearchStudentsFrappeResult>(env, FRAPPE_METHODS.searchStudents, {
    school,
    class_id: body.class_id,
    grade: body.grade,
    name_query: body.name_query,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.searchStudents);

  ctx.waitUntil(collectTelemetry(env, `school:${school}`, body._t).catch(() => {}));

  return ok({ results: result.results, found_via: result.found_via });
}

/**
 * Matches build_school_login_payload's return shape (tap_lms/shared/auth/school/
 * confirm.py): get_profile_select_payload's usual post-login fields, with
 * course_id/course_name overwritten from Class.course_vertical → Course Verticals.
 * course_id/course_name are nullable now — a stale pre-migration Class row could
 * have course_vertical unset, in which case both come back null. The wire keys
 * stay course_id/course_name (not renamed to course_vertical_id/
 * course_vertical_name) per the Frappe-side decision to keep this payload shape
 * stable for existing consumers — only the source and nullability changed.
 */
interface SchoolLoginResumeFields {
  student_id: string;
  name: string;
  grade: string;
  points: number;
  gems: number;
  current_learning_unit: string | null;
  completed_activities?: string[];
  last_activity_type: LastActivityType;
  state_id: string;
  district_id: string;
  school_id: string;
  state_name: string;
  district_name: string;
  school_name: string;
  /** Vertical-sourced (Class.course_vertical → Course Verticals.name, the
   *  vertical's short label id), nullable since the Class row's course_vertical
   *  could in principle be unset. */
  course_id: string | null;
  /** Vertical-sourced (Course Verticals.name1, the vertical's full display
   *  name), nullable for the same reason as course_id. */
  course_name: string | null;
  language: string;
  updated_at: number;
  status?: string;
  course_completed?: boolean;
  last_completed_unit?: string | null;
}

function schoolResumeFields(r: SchoolLoginResumeFields): Record<string, unknown> {
  const tier = tierInfo(r.points);
  return {
    student_id: r.student_id,
    name: r.name,
    grade: r.grade,
    points: r.points,
    points_tier: tier.points_tier,
    gems: r.gems,
    current_learning_unit: r.current_learning_unit,
    completed_activities: r.completed_activities,
    last_activity_type: r.last_activity_type,
    state_id: r.state_id,
    district_id: r.district_id,
    school_id: r.school_id,
    state_name: r.state_name,
    district_name: r.district_name,
    school_name: r.school_name,
    course_id: r.course_id,
    course_name: r.course_name,
    language: r.language,
    updated_at: r.updated_at,
    status: r.status,
    course_completed: r.course_completed,
    last_completed_unit: r.last_completed_unit,
  };
}

interface ConfirmBody {
  class_id?: string;
  student_id?: string;
  found_via?: string;
  _t?: unknown;
}

type ConfirmFrappeResult = SchoolLoginResumeFields;

const VALID_FOUND_VIA = new Set(["class_roster", "school_search"]);

async function confirm(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_CONFIRM, analytics, ctx);

  const cfg = config(env, env as unknown as Record<string, string>, ctx);
  const body = (await req.json().catch(() => ({}))) as ConfirmBody;

  if (!body.class_id || typeof body.class_id !== "string") throw invalidInput("class_id missing");
  assertValidClassId(body.class_id.trim());
  if (!body.student_id || typeof body.student_id !== "string") throw invalidInput("student_id missing");
  if (!body.found_via || !VALID_FOUND_VIA.has(body.found_via)) {
    throw invalidInput("found_via must be 'class_roster' or 'school_search'");
  }

  const result = await fetchFrappe<ConfirmFrappeResult>(env, FRAPPE_METHODS.confirmStudent, {
    school,
    class_id: body.class_id,
    student_id: body.student_id,
    found_via: body.found_via,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.confirmStudent);

  setStudentId(result.student_id);

  const token = await mintStudentToken(result.student_id, env, cfg.STUDENT_TOKEN_TTL_SECONDS);

  ctx.waitUntil(collectTelemetry(env, result.student_id, body._t).catch(() => {}));

  return ok({
    token,
    active_student_id: result.student_id,
    ...schoolResumeFields(result),
  });
}

export const schoolHandlers = { resolve, findClassByCode, getClassRoster, searchStudents, confirm };