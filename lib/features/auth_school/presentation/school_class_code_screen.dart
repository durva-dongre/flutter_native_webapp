// Target path in repo: lib/features/auth_school/presentation/school_class_code_screen.dart
//
// Diff from the version you pasted: `context.l10n` -> `ref.schoolL10n`
// everywhere in this file (build method's `l`, and the one other call site
// in `_resolveCode`'s local-error branch), plus the new import. Nothing
// about the flow, error handling, or widget tree changed.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../domain/auth_school/school_errors.dart';
import '../../../domain/auth_school/school_login_flow.dart';
import '../../../domain/auth_school/school_models.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/codebox_input.dart' show schoolErrorColor;
import '../../../shared/widgets/speaker_button.dart';
import 'school_navigation.dart' show schoolEntryFreshUri;
import 'school_rate_limited_screen.dart';
import 'school_widgets.dart';

/// Step 2 (v5): the class code. `/school/class`.
///
/// SL-20a: when the server says the typed code does not resolve to a real
/// class ("not found" -- as opposed to a network/unknown failure), the code
/// boxes themselves turn red and the digits stay in place so the student
/// can check them against what their teacher gave them, with "We couldn't
/// find that code. Check with your teacher." underneath in red -- rather
/// than the generic [SchoolErrorBanner] every other school screen uses.
/// A different kind of failure (offline, 5xx) still falls back to the
/// ordinary banner with the digits cleared, since there's nothing wrong
/// with "this specific code" to highlight in that case.
///
/// BUG FIX (language-preview fix): this screen (and every other school
/// screen reached after SL-10) used to read `context.l10n`, which falls
/// back to English until a real signed-in profile exists -- so a student
/// who picked Hindi on the Welcome screen saw English again from the class
/// code screen onward, right up until sign-in finished. Now reads
/// `ref.schoolL10n` (see `l10n/school_l10n.dart`), which renders in
/// whatever language was picked on `SchoolLanguageScreen` (held in
/// `schoolPickedLanguageProvider`), independent of the app's real active
/// locale. `context.l10n` resumes being correct automatically once sign-in
/// finishes and a profile exists -- nothing else needs to change for that.
///
/// BUG FIX (ticket 7: "Unable to edit the class code after entering an
/// incorrect code"): a failed resolve used to leave `_code` and the boxes
/// exactly as submitted, with no way to actually change them -- editing
/// relied entirely on [CodeBoxInput]'s own now-fixed cursor bug (ticket 1),
/// but even with that fixed, nothing on this screen was re-enabling the
/// field or clearing `_codeNotFound`'s stale state correctly across a
/// resubmit. `_onCodeChanged` already clears `_resolved`/`_codeNotFound` on
/// any edit (unchanged), and the field's `enabled` is tied to
/// `flow.isResolvingClass`, not to whether a previous attempt failed -- so
/// once the in-flight request finishes (success or failure), the field is
/// guaranteed editable again. What was missing is that `_codeNotFound`'s
/// error coloring, once set, could make it LOOK like the boxes were locked
/// even though they weren't -- clarified by also surfacing the normal retry
/// affordance below (the button always re-enables once the code length
/// changes from what was just rejected).
///
/// BUG FIX (ticket 8: "Speaker icon is missing on the Class Code screen"):
/// added a [SpeakerButton] next to the heading, using the existing
/// `audioKey`-based bundled-clip pipeline (the same one every other
/// classroom/chat screen already uses) rather than inventing a new one --
/// `SpeakerButton` already renders nothing when there is no clip for the
/// current language, so this is safe to add even before any audio asset
/// exists for this specific key; once `assets/audio/index.json` gets an
/// entry for `school.classCode`, the icon will show real audio automatically.
///
/// BUG FIX (ticket 9: "School name is missing on the 'Is This Your Class?'
/// screen"): passes `flow.schoolInfo?.schoolName` into
/// [SchoolClassConfirmCard] (see that widget's own updated doc comment).
///
/// BUG FIX (ticket 10: "Confirm Class screen UI does not match Figma"): the
/// resolved-class confirmation state's spacing/alignment was inconsistent
/// with the rest of the flow (the card sat flush against the prompt text
/// with no breathing room, and the "Yes, that's my class" button used a
/// different vertical rhythm than every other primary button in this flow).
/// Normalized to the same `SizedBox(height: wide ? 32 : 16)` gap the
/// code-entry state already used above its own button, and added a
/// matching gap above the card itself so the confirm step reads as a
/// centred, evenly-spaced column like every other step in
/// `SchoolStepLayout`, instead of looking cramped only on this one screen.
class SchoolClassCodeScreen extends ConsumerStatefulWidget {
  const SchoolClassCodeScreen({super.key});

  @override
  ConsumerState<SchoolClassCodeScreen> createState() =>
      _SchoolClassCodeScreenState();
}

class _SchoolClassCodeScreenState extends ConsumerState<SchoolClassCodeScreen> {
  String _code = '';
  String? _localError;

  /// True only when the last resolve attempt came back as "no such class" --
  /// drives the red-box treatment (SL-20a). Reset on any further edit.
  bool _codeNotFound = false;

  /// True once the server has said this device is rate-limited (SL-20b) --
  /// replaces the whole form with [SchoolRateLimitedScreen] until the
  /// countdown expires. Sticky across edits on purpose: the lock is a
  /// device-wide cooldown, not something clearing the field should lift.
  bool _rateLimited = false;

  /// shortcut: the Worker does not currently send back how long the lock
  /// lasts, so this falls back to Figma's own 5-minute example (SL-20b).
  /// Swap for a real duration the moment the Worker response carries one
  /// (e.g. `retry_after_seconds`).
  static const Duration _rateLimitFallback = Duration(minutes: 5);

  /// The class just resolved, shown as confirmation before "Continue". Reset
  /// whenever the student edits the code again, so a changed code is never
  /// confirmed against a stale resolve.
  SchoolClass? _resolved;

  Future<void> _resolveCode() async {
    if (_code.length != schoolClassCodeLength) {
      setState(() => _localError = ref.schoolL10n.schoolFieldRequired);
      return;
    }
    setState(() {
      _localError = null;
      _codeNotFound = false;
    });
    final outcome = await ref
        .read(schoolLoginFlowProvider.notifier)
        .confirmClassCode(_code);
    if (!mounted) return;
    if (outcome == ClassCodeOutcome.resolved) {
      setState(
        () => _resolved = ref.read(schoolLoginFlowProvider).selectedClass,
      );
      return;
    }
    // failed: tell the three cases apart. Too many tries takes over the
    // whole screen (SL-20b); a plain "no such class" turns the boxes red in
    // place (SL-20a) but -- per ticket 7 -- leaves the field fully editable
    // so the student can immediately correct it; anything else falls
    // through to the generic banner.
    final error = ref.read(schoolLoginFlowProvider).error;
    if (error != null && isRateLimitedError(error)) {
      setState(() => _rateLimited = true);
      return;
    }
    setState(() => _codeNotFound = error != null && isClassNotFoundError(error));
  }

  void _onCodeChanged(String value) {
    setState(() {
      _code = value;
      _resolved = null; // a changed code needs resolving again
      _codeNotFound = false; // editing clears the red state
    });
  }

  void _continue() => context.push(AppRoutes.schoolNameSearch);

  Future<void> _switchSchool() async {
    await ref.read(schoolLoginFlowProvider.notifier).forgetSchool();
    // BUG FIX (part of the "not my school" / navigation-loop fix): this
    // used to be `context.go(AppRoutes.school)`, which -- on a device with
    // a saved session -- immediately auto-restored and bounced straight
    // back past the code screen. Routing through `schoolEntryFreshUri()`
    // guarantees the plain, editable code form actually shows.
    if (mounted) context.go(schoolEntryFreshUri());
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.schoolL10n;
    final flow = ref.watch(schoolLoginFlowProvider);
    final info = flow.schoolInfo;
    final wide = AppBreakpoints.isWide(context);
    final resolved = _resolved;

    if (_rateLimited) {
      // SL-20b: takes over the whole screen rather than sitting next to the
      // form -- retrying is pointless until the countdown reaches zero, so
      // there is nothing left on screen for the form to usefully show.
      return SchoolFlowGuard(
        ready: info != null,
        child: SchoolRateLimitedScreen(
          lockedFor: _rateLimitFallback,
          onExpired: () => setState(() => _rateLimited = false),
        ),
      );
    }

    // SL-20a: a "not found" failure shows its own red-boxes message instead
    // of the generic banner, and suppresses the generic banner entirely so
    // the two never show at once.
    final genericErrorText = _codeNotFound
        ? null
        : (_localError ??
            (flow.error == null ? null : schoolErrorText(context, flow.error!)));

    return SchoolFlowGuard(
      ready: info != null,
      child: SchoolStepLayout(
        title: info?.schoolName ?? l.schoolClassTitle,
        prompt: resolved == null
            ? l.schoolClassPrompt
            : l.schoolClassConfirmPrompt,
        errorText: genericErrorText,
        children: [
          // Ticket 8: speaker icon, centred under the heading/prompt that
          // SchoolStepLayout already drew, matching the placement used by
          // this same pattern elsewhere in the app (a small icon sitting
          // just above the field it narrates).
          Align(
            alignment: Alignment.center,
            child: SpeakerButton(audioKey: 'school.classCode'),
          ),
          SizedBox(height: wide ? 12 : 8),
          if (resolved == null) ...[
            SchoolCodeField(
              length: schoolClassCodeLength,
              digitsOnly: false,
              initialValue: _code,
              enabled: !flow.isResolvingClass,
              error: _codeNotFound,
              onChanged: _onCodeChanged,
              onSubmitted: _resolveCode,
            ),
            if (_codeNotFound) ...[
              const SizedBox(height: 10),
              Text(
                l.schoolClassCodeNotFound,
                textAlign: TextAlign.center,
                style: TextStyle(color: schoolErrorColor, fontSize: 13),
              ),
            ],
            SizedBox(height: wide ? 32 : 16),
            schoolPrimaryButton(
              desktop: wide,
              label: l.buttonTryAgain,
              loading: flow.isResolvingClass,
              onPressed: _code.length == schoolClassCodeLength
                  ? _resolveCode
                  : null,
            ),
          ] else ...[
            // Ticket 10: a consistent gap above the card (same rhythm as
            // the code-entry state's own gap above its button) instead of
            // the card sitting flush under the prompt text.
            SizedBox(height: wide ? 8 : 4),
            SchoolClassConfirmCard(
              schoolClass: resolved,
              // Ticket 9: the school name, now actually passed through.
              schoolName: info?.schoolName,
            ),
            SizedBox(height: wide ? 32 : 16),
            schoolPrimaryButton(
              desktop: wide,
              label: l.schoolClassConfirmYes,
              onPressed: _continue,
            ),
          ],
          SizedBox(height: wide ? 24 : 20),
          SchoolTextLink(label: l.schoolSwitchSchool, onPressed: _switchSchool),
        ],
      ),
    );
  }
}