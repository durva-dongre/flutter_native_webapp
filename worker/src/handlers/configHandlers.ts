/**
 * handlers/configHandlers.ts — GET /app/config. Lets the app draw a tier progress bar,
 * know the gallery page size, and now also render video/quiz/submission-related UI
 * (accepted upload formats, attempt/weekly caps, reward numbers) without hard-coding
 * any of it, and lets ops change thresholds without an app release.
 *
 * video / quiz / submission blocks, added this revision:
 *   - `video` / `quiz` carry only their one reward number each (Contract §0.1) —
 *     there's no separate structural config for these two (no formats/caps of their
 *     own), so each block is intentionally small.
 *   - `submission` carries both STRUCTURAL info (accepted formats/extensions/content
 *     types per submission_type, byte ceilings — all already known to the Worker via
 *     storage/keys.ts, zero Frappe dependency) and the REWARD/CAP numbers that live in
 *     Frappe's Shared Settings (first-attempt bonus, grading-time bonus, attempt cap,
 *     weekly cap), fetched through storage/rewardConfig.ts's cached wrapper.
 *
 * `languages` block (NEW): the deployment's full TAP Language list, fetched through
 * storage/languageConfig.ts's own cached wrapper — same caching cadence and
 * graceful-fallback posture as rewardConfig. Lets the app render a language picker
 * (onboarding, update_profile) without hardcoding the list, and lets ops add a
 * language in Frappe with no app release. Carries both a {code: name} map
 * (languages.by_code) and an ordered list (languages.list) — see
 * storage/languageConfig.ts for why both shapes are sent.
 *
 * Reward numbers here are DISPLAY-ONLY — e.g. so the app can show "submit now for
 * +25 points" or "one more correct answer = +1 point" without hardcoding a number
 * that Frappe could change at any time. The Worker still performs no reward
 * computation or cap enforcement of its own (Contract §14) — every actual award and
 * every actual cap check still happens exclusively in Frappe, reported back as-is on
 * the write/sync responses. A client must never treat these numbers as authoritative
 * for anything beyond display.
 *
 * No later_remind_days / later_max_open here anymore — "do later" keeps no list and no
 * reminder schedule, so there's nothing about it left to configure.
 */

import type { Env } from "../env";
import { ok } from "../util/errors";
import { config } from "../config/index";
import { DEFAULT_POINT_TIERS } from "../constants/pointTiers";
import { ACCEPTED_FORMATS_FOR, SUBMISSION_TYPES, EXT_FOR, CONTENT_TYPE_FOR } from "../storage/keys";
import { getRewardConfig } from "../storage/rewardConfig";
import { getLanguageConfig } from "../storage/languageConfig";

/** Structural, zero-Frappe-dependency view of ACCEPTED_FORMATS_FOR, keyed by
 *  submission_type, each entry naming its accepted format keys, the default format
 *  for that type, and each format's own extension + content type. Built once from
 *  storage/keys.ts's own tables so this can never drift from what request_upload /
 *  submit_artwork actually accept. */
function buildSubmissionFormatsBlock(): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const submissionType of SUBMISSION_TYPES) {
    const table = ACCEPTED_FORMATS_FOR[submissionType];
    out[submissionType] = {
      default_format: EXT_FOR[submissionType],
      default_content_type: CONTENT_TYPE_FOR[submissionType],
      accepted_formats: Object.keys(table),
      formats: Object.fromEntries(
        Object.entries(table).map(([key, format]) => [key, { ext: format.ext, content_type: format.contentType }])
      ),
    };
  }
  return out;
}

async function appConfig(_req: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
  const cfg = config(env, env as unknown as Record<string, string>, ctx);

  // Point tiers can be D1-overridden via POINT_TIERS_JSON; fall back to the constants
  // file otherwise. (Wiring kept intentionally simple — see constants/pointTiers.ts.)
  const tiers = DEFAULT_POINT_TIERS;

  // Cached, graceful-fallback read of Frappe's Shared-Settings reward/cap numbers —
  // never throws, never blocks this response on a slow/unavailable Frappe call for
  // longer than the underlying fetchFrappe timeout once per TTL window.
  const rewardConfig = await getRewardConfig(env);

  // Cached, graceful-fallback read of Frappe's TAP Language rows — same posture as
  // rewardConfig above: never throws, serves the last known-good list (or an empty
  // one on a first-ever failure) rather than failing this whole response.
  const languageConfig = await getLanguageConfig(env);

  return ok(
    {
      tiers,
      tiers_version: cfg.POINT_TIERS_VERSION,
      gallery_page_default: cfg.GALLERY_PAGE_DEFAULT,
      gallery_page_max: cfg.GALLERY_PAGE_MAX,
      upload_max_bytes_image: cfg.UPLOAD_MAX_BYTES_IMAGE,
      upload_max_bytes_video: cfg.UPLOAD_MAX_BYTES_VIDEO,

      // Display-only reward number for a genuine first watch (Contract §0.1:
      // points_for_video(), default 10). A repeat watch always awards 0 — that's
      // not a separate configurable number, so it isn't listed here.
      video: {
        points_complete: rewardConfig.points_video_complete,
      },

      // Display-only per-correct-answer reward (Contract §0.1:
      // points_per_quiz_correct(), default 1). A quiz's total award is always
      // correct_count × this value, computed by Frappe at submit time — the Worker
      // never computes it itself, this is purely what the app can show ahead of time
      // (e.g. "each correct answer is worth N points").
      quiz: {
        points_per_correct_answer: rewardConfig.points_per_correct_answer,
      },

      submission: {
        // Structural: accepted submission_type/format/extension/content-type
        // combinations and their byte ceilings — identical source of truth
        // request_upload and submit_artwork already validate against
        // (storage/keys.ts), so this can never drift from actual server behavior.
        types: SUBMISSION_TYPES,
        formats: buildSubmissionFormatsBlock(),
        max_bytes: {
          image: cfg.UPLOAD_MAX_BYTES_IMAGE,
          video: cfg.UPLOAD_MAX_BYTES_VIDEO,
        },

        // Display-only reward numbers (Contract §0.1):
        //   - points_submission_first_attempt: awarded at submit time, attempt #1 only.
        //   - points_submission_review_valid / gems_submission_review_valid: awarded
        //     at grading time, only for result_status "Success - Original".
        points_first_attempt: rewardConfig.points_submission_first_attempt,
        points_review_valid: rewardConfig.points_submission_review_valid,
        gems_review_valid: rewardConfig.gems_submission_review_valid,

        // Display-only caps (Contract §0.1's Caps table) — Frappe-configured,
        // Frappe-enforced. The Worker performs no cap enforcement of its own; these
        // are surfaced purely so the app can show e.g. "1 attempt remaining" context
        // or a disabled submit button ahead of an actual CONFLICT from the server.
        max_attempts_per_assignment: rewardConfig.max_submission_attempts,
        max_submissions_per_week: rewardConfig.max_submissions_per_week,
      },

      // NEW: deployment-wide TAP Language list, cached the same way reward config
      // is. by_code is a {code: display_name} map; list is the same rows as an
      // ordered array — the app can use whichever shape is more convenient for its
      // picker UI, both carry identical data.
      languages: {
        by_code: languageConfig.by_code,
        list: languageConfig.languages,
      },
    },
    { httpStatus: 200 }
  );
}

export const configHandlers = { appConfig };