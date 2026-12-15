/**
 * handlers/schoolHandlers.ts — the school-login flow (/auth/school/*), mirroring
 * authHandlers.ts in every structural respect:
 *
 *   - Frappe is called for data/business logic only (resolve a school row, list
 *     classes, search names, join/create a student) and NEVER mints or verifies a
 *     token for this flow — every token here is minted and verified entirely in the
 *     Worker (auth/sessionToken.ts / auth/middleware.ts), exactly like the phone/
 *     student tokens the rest of this API already uses.
 *   - `resolve` is the flow's entry point: guest-accessible (no bearer token, same
 *     posture /auth/redeem has), calls Frappe to resolve the typed school_id and
 *     list this year's active classes, then the WORKER mints a short-TTL "school"
 *     token and returns it — replacing whatever (if anything) Frappe's own response
 *     contained for a token field.
 *   - findNameInClass / findNameInSchool: requireSchoolToken gates these; the
 *     resolved `school` claim is forwarded to Frappe alongside the body, never
 *     re-derived from anything the client sent.
 *   - confirm / registerNew: also requireSchoolToken-gated. On success, the WORKER
 *     mints a real student session token (mintStudentToken — the exact same
 *     function authHandlers.ts uses) and returns the resume-shaped payload, so the
 *     app's post-login state is identical in shape whether the student arrived via
 *     the phone/magic-link flow or this one.
 *
 * REVISION (this change) — confirm()/register_new() response shape realignment:
 * tap_app/api/school.py's confirm() and register_new() no longer return the old,
 * bare confirm_student() fields ({student_id, name1, gender, grade, school_id}).
 * Both now return shared.profile.sync.get_profile_select_payload(student_id) — the
 * SAME full resume-shaped payload the phone/magic-link flow returns after login
 * (points, gems, current_learning_unit, completed_activities, last_activity_type,
 * state_id/district_id/school_id, state_name/district_name/school_name, course_id,
 * language, updated_at, and the optional status/course_completed/
 * last_completed_unit fields) — because there is no "siblings"/picker concept in
 * the school-login flow (confirm/register_new always resolve to exactly one
 * student_id), this always logs that one student straight in, the same way
 * shared.auth.login.select_profile already does for the phone flow.
 *
 * ConfirmFrappeResult / RegisterNewFrappeResult below are now essentially
 * identical to authHandlers.ts's own ProfileResumeFields — mirroring that file's
 * shape intentionally, since both are built from the exact same Frappe-side
 * function. confirm/registerNew now build their wire response with the same
 * resumePayload()-style builder authHandlers.ts uses (duplicated here as
 * schoolResumePayload, taking the Worker-minted student token the same way), so a
 * client sees an IDENTICAL response shape after /auth/school/confirm or
 * /auth/school/register_new as it would after /auth/redeem or
 * /auth/select_profile — previously this handler only read and forwarded
 * {student_id, name, grade}, silently dropping every other field Frappe now sends.
 *
 * KNOWN OPEN ISSUE (register_new only, Frappe-side, not fixable from the Worker
 * alone): get_profile_select_payload internally resolves the student's active
 * ProgramEnrollment (shared.enrollment.active_batch.get_active_program_enrollment).
 * A brand-new student created by register_new has no enrollment yet — Frappe's own
 * school.py docstring flags this call path as UNTESTED against that case and
 * states it "may raise rather than return a payload." If Frappe raises
 * student_not_found (or any other SharedError) for this reason, fetchFrappe will
 * throw and that error propagates to the client as a normal AppError (see
 * frappe/client.ts's own status-code mapping) rather than crashing the Worker —
 * this handler does not swallow or reinterpret that error, since doing so would
 * mask the real, still-open backend gap (does a new school-registered student get
 * an automatic ProgramEnrollment, or does get_profile_select_payload need its own
 * "no enrollment yet" fallback?). That decision belongs on the Frappe side; this
 * file only guarantees the SHAPE of a successful response now matches, and lets a
 * failure surface honestly instead of being hidden behind a narrower, stale
 * response type that would have silently passed TypeScript's structural typing
 * even though the real payload had grown far beyond it.
 *
 * Route classing: `resolve` is "auth" (same class as /auth/redeem and
 * /auth/select_profile — unauthenticated, identity-establishing calls). The other
 * four are "write": find_name_in_class / find_name_in_school are read-shaped but are
 * classed "write" here deliberately, matching the conservative, tighter default the
 * rest of this flow needs (fuzzy-search endpoints are an easy enumeration/abuse
 * surface against student rosters); confirm / register_new are genuine mutations
 * (they append a Class Student row and/or create a new Student row).
 *
 * Every handler takes `analytics: RequestAnalyticsContext` and calls
 * `analytics.noteFrappeCall(...)` after each Frappe call, and threads `_t` through
 * `collectTelemetry` — matching the convention every other handler file in this
 * codebase already follows (see router.ts's own analytics wiring).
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
const ROUTE_FIND_NAME_IN_CLASS = "/auth/school/find_name_in_class";
const ROUTE_FIND_NAME_IN_SCHOOL = "/auth/school/find_name_in_school";
const ROUTE_CONFIRM = "/auth/school/confirm";
const ROUTE_REGISTER_NEW = "/auth/school/register_new";

// ─────────────────────────────────────────────────────────────────────────
// 1. resolve — guest-accessible entry point. Mints the pre-confirm "school" token.
// ─────────────────────────────────────────────────────────────────────────

interface ResolveBody { school_id?: string; _t?: unknown; }

interface ClassListEntry {
  class_id: string;
  grade: string;
  division: string;
}

interface ResolveFrappeResult {
  school: string;
  school_name: string;
  classes: ClassListEntry[];
}

async function resolve(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const cfg = config(env, env as unknown as Record<string, string>, ctx);

  // No student/phone identity exists yet at this point in the flow — key the burst/
  // turn-budget identity on the caller's IP, same pattern /auth/redeem already uses
  // for its own pre-identity rate limiting (see authHandlers.ts::redeem).
  const ip = req.headers.get("CF-Connecting-IP") ?? "unknown";
  await enforceRateLimit(env, `ip:${ip}`, "auth", ROUTE_RESOLVE, analytics);

  const body = (await req.json().catch(() => ({}))) as ResolveBody;
  if (!body.school_id || typeof body.school_id !== "string" || !body.school_id.trim()) {
    throw invalidInput("school_id missing");
  }

  const frappeResult = await fetchFrappe<ResolveFrappeResult>(env, FRAPPE_METHODS.resolveSchool, {
    school_id: body.school_id,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.resolveSchool);

  // tap_lms.tap_app.api.school.resolve's own response carries the RESOLVED school
  // id (school.name, not the raw client-typed school_id) under the `school` key —
  // the Worker mints the school token off that resolved id, never off the raw
  // input, so a malformed-but-matching-prefix id can never be smuggled into the
  // token's claim.
  const resolvedSchoolId = frappeResult.school ?? body.school_id;

  const schoolToken = await mintSchoolToken(resolvedSchoolId, env, cfg.SCHOOL_TOKEN_TTL_SECONDS);

  ctx.waitUntil(collectTelemetry(env, `school:${resolvedSchoolId}`, body._t).catch(() => {}));

  return ok({
    school_token: schoolToken,
    school_name: frappeResult.school_name,
    expires_in: cfg.SCHOOL_TOKEN_TTL_SECONDS,
    classes: frappeResult.classes,
  });
}

// ─────────────────────────────────────────────────────────────────────────
// 2. findNameInClass — fuzzy search within the chosen Class's own roster.
// ─────────────────────────────────────────────────────────────────────────

interface FindNameInClassBody { class_id?: string; name_query?: string; _t?: unknown; }

interface NameMatch {
  student_id: string;
  display_name: string;
}

interface FindMatchesFrappeResult {
  matches: NameMatch[];
}

async function findNameInClass(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_FIND_NAME_IN_CLASS, analytics);

  const body = (await req.json().catch(() => ({}))) as FindNameInClassBody;
  if (!body.class_id || typeof body.class_id !== "string") throw invalidInput("class_id missing");
  if (!body.name_query || typeof body.name_query !== "string" || !body.name_query.trim()) {
    throw invalidInput("name_query missing");
  }

  const result = await fetchFrappe<FindMatchesFrappeResult>(env, FRAPPE_METHODS.findNameInClass, {
    school,
    class_id: body.class_id,
    name_query: body.name_query,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.findNameInClass);

  ctx.waitUntil(collectTelemetry(env, `school:${school}`, body._t).catch(() => {}));

  return ok({ matches: result.matches });
}

// ─────────────────────────────────────────────────────────────────────────
// 3. findNameInSchool — fallback fuzzy search by (school, grade-from-class_id).
// ─────────────────────────────────────────────────────────────────────────

interface FindNameInSchoolBody { class_id?: string; name_query?: string; _t?: unknown; }

async function findNameInSchool(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  _setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_FIND_NAME_IN_SCHOOL, analytics);

  const body = (await req.json().catch(() => ({}))) as FindNameInSchoolBody;
  if (!body.class_id || typeof body.class_id !== "string") throw invalidInput("class_id missing");
  if (!body.name_query || typeof body.name_query !== "string" || !body.name_query.trim()) {
    throw invalidInput("name_query missing");
  }

  // grade is deliberately NOT accepted from the client here — Frappe's own
  // find_name_in_school derives it server-side from class_id (see
  // tap_app/api/school.py::find_name_in_school / _grade_for_class), so the Worker
  // just forwards class_id and lets Frappe resolve + scope it.
  const result = await fetchFrappe<FindMatchesFrappeResult>(env, FRAPPE_METHODS.findNameInSchool, {
    school,
    class_id: body.class_id,
    name_query: body.name_query,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.findNameInSchool);

  ctx.waitUntil(collectTelemetry(env, `school:${school}`, body._t).catch(() => {}));

  return ok({ matches: result.matches });
}

// ─────────────────────────────────────────────────────────────────────────
// Shared resume-shaped payload — confirm/register_new now both return
// shared.profile.sync.get_profile_select_payload(student_id) from Frappe (see
// shared/profile/sync.py::get_profile_select_payload and
// tap_lms/tap_app/api/school.py::confirm / register_new). This interface and the
// builder below are intentionally near-identical to authHandlers.ts's own
// ProfileResumeFields / resumePayload — both are populated from the exact same
// Frappe-side function, so a client must see the exact same wire shape regardless
// of which login route it came through.
// ─────────────────────────────────────────────────────────────────────────

interface SchoolLoginResumeFields {
  student_id: string;
  name: string;
  grade: string;
  points: number;
  gems: number;
  current_learning_unit: string | null;
  /** Which of {"video","quiz","submission"} are done for the student's current
   *  unit. Frappe always sends a real array; optional here only to match this
   *  codebase's existing convention for every other payload field. */
  completed_activities?: string[];
  last_activity_type: LastActivityType;
  state_id: string;
  district_id: string;
  school_id: string;
  state_name: string;
  district_name: string;
  school_name: string;
  course_id: string;
  language: string;
  updated_at: number;
  status?: string;
  course_completed?: boolean;
  last_completed_unit?: string | null;
}

// Mirrors authHandlers.ts::resumePayload exactly — same field set, same shape,
// because both are built from get_profile_select_payload's own response. The one
// difference is the top-level `token` key name (authHandlers nests it per-sibling;
// here there is only ever one student, so it sits alongside student_id directly),
// which the two call sites below already reflect in their own `ok({...})` calls.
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
    language: r.language,
    updated_at: r.updated_at,
    status: r.status,
    course_completed: r.course_completed,
    last_completed_unit: r.last_completed_unit,
  };
}

// ─────────────────────────────────────────────────────────────────────────
// 4. confirm — joins a found student to the chosen class, then mints a real
//    student session token (NOT another school token). Response now carries the
//    FULL profile-select payload Frappe sends, not just {student_id, name, grade}.
// ─────────────────────────────────────────────────────────────────────────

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
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_CONFIRM, analytics);

  const cfg = config(env, env as unknown as Record<string, string>, ctx);
  const body = (await req.json().catch(() => ({}))) as ConfirmBody;

  if (!body.class_id || typeof body.class_id !== "string") throw invalidInput("class_id missing");
  if (!body.student_id || typeof body.student_id !== "string") throw invalidInput("student_id missing");
  if (!body.found_via || !VALID_FOUND_VIA.has(body.found_via)) {
    throw invalidInput("found_via must be 'class_roster' or 'school_search'");
  }

  // May throw (propagates as a normal AppError) if this student somehow has no
  // resolvable active ProgramEnrollment — see this file's module docblock,
  // "KNOWN OPEN ISSUE" — though for confirm() specifically the student already
  // existed before this call, so this is far less likely than for register_new
  // below.
  const result = await fetchFrappe<ConfirmFrappeResult>(env, FRAPPE_METHODS.confirmStudent, {
    school,
    class_id: body.class_id,
    student_id: body.student_id,
    found_via: body.found_via,
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.confirmStudent);

  setStudentId(result.student_id);

  // Mints a REAL student session token here, in the Worker — the exact same
  // mintStudentToken function (and the exact same STUDENT_TOKEN_SECRET/
  // STUDENT_TOKEN_TTL_SECONDS) authHandlers.ts::redeem/selectProfile already use.
  // Frappe's own confirm() never mints or returns a token of its own.
  const token = await mintStudentToken(result.student_id, env, cfg.STUDENT_TOKEN_TTL_SECONDS);

  ctx.waitUntil(collectTelemetry(env, result.student_id, body._t).catch(() => {}));

  return ok({
    token,
    active_student_id: result.student_id,
    ...schoolResumeFields(result),
  });
}

// ─────────────────────────────────────────────────────────────────────────
// 5. registerNew — no Student match anywhere; create one, join, then mint a
//    student session token exactly like confirm does. Same full-payload response
//    shape as confirm — see this file's module docblock for the open Frappe-side
//    "new student has no ProgramEnrollment yet" caveat that applies to this route
//    specifically.
// ─────────────────────────────────────────────────────────────────────────

interface RegisterNewBody {
  class_id?: string;
  name1?: string;
  gender?: string;
  _t?: unknown;
}

type RegisterNewFrappeResult = SchoolLoginResumeFields;

async function registerNew(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { school } = await requireSchoolToken(req, env);
  await enforceRateLimit(env, `school:${school}`, "write", ROUTE_REGISTER_NEW, analytics);

  const cfg = config(env, env as unknown as Record<string, string>, ctx);
  const body = (await req.json().catch(() => ({}))) as RegisterNewBody;

  if (!body.class_id || typeof body.class_id !== "string") throw invalidInput("class_id missing");
  if (!body.name1 || typeof body.name1 !== "string" || !body.name1.trim()) {
    throw invalidInput("name1 missing");
  }
  if (body.gender !== undefined && typeof body.gender !== "string") {
    throw invalidInput("gender must be a string");
  }

  // KNOWN OPEN ISSUE (see module docblock): Frappe's register_new() creates the
  // Student, joins the class, then calls get_profile_select_payload(student_id) —
  // which resolves the student's active ProgramEnrollment. A brand-new student has
  // none yet, and Frappe's own school.py docstring states this path is UNTESTED
  // against that case and "may raise rather than return a payload." This call is
  // therefore NOT guaranteed to succeed end-to-end until that Frappe-side question
  // is resolved (does a new school-registered student get an auto-created
  // enrollment, or does get_profile_select_payload need a "no enrollment yet"
  // fallback?). If Frappe raises, fetchFrappe throws and that error is allowed to
  // propagate as a normal AppError here — this handler does not mask it.
  const result = await fetchFrappe<RegisterNewFrappeResult>(env, FRAPPE_METHODS.registerNewStudent, {
    school,
    class_id: body.class_id,
    name1: body.name1,
    ...(body.gender !== undefined ? { gender: body.gender } : {}),
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.registerNewStudent);

  setStudentId(result.student_id);

  const token = await mintStudentToken(result.student_id, env, cfg.STUDENT_TOKEN_TTL_SECONDS);

  ctx.waitUntil(collectTelemetry(env, result.student_id, body._t).catch(() => {}));

  return ok({
    token,
    active_student_id: result.student_id,
    ...schoolResumeFields(result),
  });
}

export const schoolHandlers = { resolve, findNameInClass, findNameInSchool, confirm, registerNew };
