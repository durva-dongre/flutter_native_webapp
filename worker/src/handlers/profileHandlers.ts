/**
 * handlers/profileHandlers.ts
 * (docblock unchanged, plus:)
 *
 * FIX: enforceRateLimit calls now pass ctx as their 6th argument — see
 * util/rateLimit.ts's own docblock for why.
 *
 * MASKED PHONE (this revision): ProfileResult now also carries `phone` —
 * the student's own phone number, already masked for display (first 2 +
 * last 2 digits, everything else asterisked; see
 * tap_lms/shared/profile/student.py::mask_phone_for_display, which is
 * where this masking actually happens). The Worker performs no masking
 * of its own here: fetchFrappe's response already has `phone` in this
 * exact display-ready shape, and both getProfile and updateProfile below
 * just spread it straight through to the client, same as every other
 * field in ProfileResult.
 */

import { requireStudentToken } from "../auth/middleware";
import { fetchFrappe } from "../frappe/client";
import { FRAPPE_METHODS } from "../frappe/mapRequest";
import type { Env } from "../env";
import { invalidInput } from "../env";
import { ok } from "../util/errors";
import { enforceRateLimit } from "../util/rateLimit";
import { collectTelemetry } from "../telemetry/collector";
import type { RequestAnalyticsContext } from "../router";

const ROUTE_GET_PROFILE = "/profile/get_profile";
const ROUTE_UPDATE_PROFILE = "/profile/update_profile";

interface GetProfileBody { _t?: unknown; }
interface ProfileResult {
  student_id: string;
  name1: string;
  gender: string;
  language: string;
  grade: string;
  course_id: string;
  state_id: string;
  district_id: string;
  school_id: string;
  state_name: string;
  district_name: string;
  school_name: string;
  /** Already masked for display by the Frappe side (first 2 + last 2
   *  digits, rest asterisked) — see tap_lms/shared/profile/student.py::
   *  mask_phone_for_display. The Worker never sees or handles the raw
   *  phone number here and performs no masking of its own. */
  phone: string | null;
}

async function getProfile(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { studentId } = await requireStudentToken(req, env);
  setStudentId(studentId);
  await enforceRateLimit(env, studentId, "read", ROUTE_GET_PROFILE, analytics, ctx);

  const body = (await req.json().catch(() => ({}))) as GetProfileBody;

  const profile = await fetchFrappe<ProfileResult>(env, FRAPPE_METHODS.getProfile, { student_id: studentId });
  analytics.noteFrappeCall(FRAPPE_METHODS.getProfile);

  void collectTelemetry(env, studentId, body._t).catch(() => {});

  return ok({ ...profile });
}

interface UpdateProfileBody {
  name1?: string;
  language?: string;
  _t?: unknown;
}

async function updateProfile(
  req: Request,
  env: Env,
  ctx: ExecutionContext,
  setStudentId: (sid: string) => void,
  analytics: RequestAnalyticsContext
): Promise<Response> {
  const { studentId } = await requireStudentToken(req, env);
  setStudentId(studentId);
  await enforceRateLimit(env, studentId, "write", ROUTE_UPDATE_PROFILE, analytics, ctx);

  const body = (await req.json().catch(() => ({}))) as UpdateProfileBody;

  if (body.name1 === undefined && body.language === undefined) {
    throw invalidInput("at least one of name1 or language must be given");
  }
  if (body.name1 !== undefined && typeof body.name1 !== "string") {
    throw invalidInput("name1 must be a string");
  }
  if (body.language !== undefined && typeof body.language !== "string") {
    throw invalidInput("language must be a string");
  }

  const profile = await fetchFrappe<ProfileResult>(env, FRAPPE_METHODS.updateProfile, {
    student_id: studentId,
    ...(body.name1 !== undefined ? { name1: body.name1 } : {}),
    ...(body.language !== undefined ? { language: body.language } : {}),
  });
  analytics.noteFrappeCall(FRAPPE_METHODS.updateProfile);

  ctx.waitUntil(collectTelemetry(env, studentId, body._t).catch(() => {}));

  return ok({ ...profile });
}

export const profileHandlers = { getProfile, updateProfile };