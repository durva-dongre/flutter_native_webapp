/**
 * frappe/mapRequest.ts
 *
 * REVISION (this change) — added searchStudents →
 * tap_lms.tap_app.api.school.search_students. This is the "search in class,
 * fall back to search across school" endpoint: it searches class_id's own roster
 * by name first, and only if that finds nothing, falls back to a school+grade
 * search that excludes students already on another active class this academic
 * year. confirmStudent's own request/response shape is unchanged — the frontend
 * just passes whichever found_via this new endpoint returns straight back into
 * confirm, exactly as it already does with found_via from getClassRoster's list.
 *
 * Everything below is otherwise unchanged from the prior revision — see that
 * revision's own docblock for the findNameInClass / findNameInSchool /
 * registerNewStudent removal and findClassByCode / getClassRoster addition.
 */

export const FRAPPE_METHODS = {
  redeemMagicLink: "tap_lms.tap_app.api.auth.redeem_magic_link",
  selectProfile: "tap_lms.tap_app.api.auth.select_profile",
  getProfile: "tap_lms.tap_app.api.profile.get_profile",
  updateProfile: "tap_lms.tap_app.api.profile.update_profile",
  submitVideoWatched: "tap_lms.tap_app.api.progress.submit_video_watched",
  submitQuiz: "tap_lms.tap_app.api.progress.submit_quiz",
  progressSync: "tap_lms.tap_app.api.progress.progress_sync",
  lastSubmission: "tap_lms.tap_app.api.progress.last_submission",
  checkAttemptCap: "tap_lms.tap_app.api.submission.check_attempt_cap",
  submitArtwork: "tap_lms.tap_app.api.submission.submit_artwork",
  listSubmissions: "tap_lms.tap_app.api.submission.list_submissions",
  getSubmission: "tap_lms.tap_app.api.submission.get_submission",
  getProfileScope: "tap_lms.tap_app.api.profile.get_profile_scope",
  enrollEvent: "tap_lms.tap_app.api.events.enroll_event",
  isEnrolled: "tap_lms.tap_app.api.events.is_enrolled",
  getRewardConfig: "tap_lms.tap_app.api.config.get_reward_config",
  getLanguages: "tap_lms.tap_app.api.config.get_languages",

  // School-login flow.
  resolveSchool: "tap_lms.tap_app.api.school.resolve",
  findClassByCode: "tap_lms.tap_app.api.school.find_class_by_code",
  getClassRoster: "tap_lms.tap_app.api.school.get_class_roster",
  // NEW: search class roster by name, falling back to a school-wide search
  // (excluding students already on another active class) when the class roster
  // has no match.
  searchStudents: "tap_lms.tap_app.api.school.search_students",
  confirmStudent: "tap_lms.tap_app.api.school.confirm",
} as const;