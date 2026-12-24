import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../l10n/l10n.dart';
import 'school_widgets.dart';

/// Step 1: the school code. `/school`.
///
/// Both ways into the flow now land on [AppRoutes.schoolWelcome] ("Namaste!
/// I'm TAP Buddy", SL-10) before the class code step:
///
/// - A device with NO saved session types the code here, resolves it, and
///   is pushed on to `/school/welcome` (this screen's own [_continue]).
/// - A device WITH a saved session (a shared lab computer) skips the code
///   screen entirely and goes straight to `/school/welcome` ([_init]'s
///   restored branch) -- it already knows which school it is, so there's
///   nothing to type.
///
/// Either way, [SchoolLanguageScreen] (SL-10) is the one shared stop every
/// student passes through before the class code step, not just the
/// restored-session path. The code itself is typed into digit boxes (Figma
/// SL-20's OTP look), not a plain text field.
///
/// BUG FIX (ticket 4 + the "always bounces back to Welcome" navigation
/// bug): [_init] used to unconditionally try to restore a saved session
/// and -- whenever one existed -- redirect straight to `/school/welcome`,
/// with no way to opt out. That meant:
///   (a) Once a session was saved, there was no way to reach the School
///       Code screen again at all: typing `/school` directly in the
///       address bar, or navigating `pop`/`go` back to it, just bounced the
///       student straight back to Welcome every time, which is exactly
///       ticket 4's "blank page / stuck on Welcome instead of School Code".
///   (b) There was no way to say "that's not my school" from anywhere in
///       the flow and actually land back on a fresh, editable code screen,
///       since arriving at `/school` auto-restored and redirected away
///       before the student could do anything.
/// Fixed by adding [forceFresh]: when true, this screen skips the restore
/// check entirely and always shows the editable code form, regardless of
/// what is saved on the device. [SchoolLanguageScreen] now also exposes a
/// "Wrong school? Use a different code" link (see that file) that forgets
/// the saved session AND navigates here with `forceFresh: true`, and the
/// class-code and language screens' own existing "Wrong school?" links do
/// the same. Reaching `/school` by any other route (a bookmark, browser
/// back, typing the URL) still auto-restores as before, matching the
/// product requirement that a lab computer stays "signed in" to its school
/// -- `forceFresh` is only ever set true by an explicit in-app "not my
/// school" action, never by routing alone.
class SchoolEntryScreen extends ConsumerStatefulWidget {
  const SchoolEntryScreen({this.schoolId, this.forceFresh = false, super.key});

  /// A code from the address (`/school?school_id=...`), if there is one. May
  /// or may not already carry the "SC" prefix -- stripped before it's shown.
  final String? schoolId;

  /// True only when the student explicitly chose "not my school" / "use a
  /// different code" elsewhere in the flow. Skips the saved-session restore
  /// entirely so the code form always shows, even on a device with a
  /// session saved (which [SchoolLoginFlowNotifier.forgetSchool] has, by
  /// this point, already cleared anyway -- this flag just also guarantees
  /// this screen itself never races that clear with its own restore call).
  final bool forceFresh;

  @override
  ConsumerState<SchoolEntryScreen> createState() => _SchoolEntryScreenState();
}

class _SchoolEntryScreenState extends ConsumerState<SchoolEntryScreen> {
  String _digits = '';
  String? _localError;

  /// True while checking for a saved session from an earlier sign-in on
  /// this device. There is nothing to show yet -- either the next screen is
  /// reached right away, or the code form appears. Starts false when
  /// [SchoolEntryScreen.forceFresh] is set, so the code form is shown
  /// immediately with no flash of a blank restoring screen.
  late bool _restoring = !widget.forceFresh;

  @override
  void initState() {
    super.initState();
    _digits = _stripPrefix(widget.schoolId);
    if (!widget.forceFresh) {
      _init();
    } else {
      // Still reset the flow so a leftover resolved school from a previous
      // attempt does not leak into a "fresh" code entry.
      ref.read(schoolLoginFlowProvider.notifier).reset();
    }
  }

  String _stripPrefix(String? raw) {
    final value = (raw ?? '').trim().toUpperCase();
    return value.startsWith(schoolCodePrefix)
        ? value.substring(schoolCodePrefix.length)
        : value;
  }

  Future<void> _init() async {
    final notifier = ref.read(schoolLoginFlowProvider.notifier);
    notifier.reset();
    final requestedId = _digits.isEmpty ? null : '$schoolCodePrefix$_digits';
    final restored = await notifier.restoreSession(
      expectedSchoolId: requestedId,
    );
    if (!mounted) return;
    if (restored) {
      // Already signed in to a school on this device: skip the code
      // entirely and greet the next student with the language picker
      // (SL-10).
      context.go(AppRoutes.schoolWelcome);
      return;
    }
    setState(() => _restoring = false);
  }

  Future<void> _continue() async {
    if (_digits.length != schoolCodeLength) {
      setState(() => _localError = context.l10n.schoolFieldRequired);
      return;
    }
    setState(() => _localError = null);
    final code = '$schoolCodePrefix$_digits';
    final ok = await ref.read(schoolLoginFlowProvider.notifier).resolve(code);
    if (!mounted) return;
    if (ok) {
      // A freshly typed code goes through the same "Namaste!" language
      // stop (SL-10) as a restored session, before the class code step.
      //
      // BUG FIX (ticket 3: "URL is not updated after navigating to the
      // Welcome page"): this used to be `context.push(...)`. `push` adds a
      // new page on top without necessarily driving the platform's address
      // bar/history the way `go` does for this app's router config, which
      // is why the browser URL stayed on `/#/school` even though the
      // Welcome screen itself rendered correctly. `go` updates the current
      // location (and therefore the address bar) to `/school/welcome`,
      // matching what every other step-to-step move in this flow already
      // does (e.g. `SchoolClassCodeScreen._continue` uses `push` because
      // Back should return to the class-code step -- that is still
      // correct there; this one move, code -> welcome, specifically needs
      // the URL to reflect "we have left the code screen", so `go` is
      // right here instead).
      context.go(AppRoutes.schoolWelcome);
    }
  }

  /// "Not my school? Use a different code" -- the new link on this screen
  /// itself (for the case where a school just resolved but the student
  /// realizes it's wrong before going further), AND the shared target that
  /// every other "Wrong school?" link further into the flow routes to.
  /// Forgets whatever session is saved and returns here with
  /// [SchoolEntryScreen.forceFresh] so the code form is guaranteed to show,
  /// never bouncing back to Welcome.
  Future<void> _notMySchool() async {
    await ref.read(schoolLoginFlowProvider.notifier).forgetSchool();
    if (!mounted) return;
    setState(() {
      _digits = '';
      _localError = null;
    });
    // go (not push): this replaces the current /school location outright,
    // so Back does not return to a stale pre-reset state, and the address
    // bar unambiguously reflects "fresh code entry".
    context.go(Uri(path: AppRoutes.school).toString());
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final l = context.l10n;
    final flow = ref.watch(schoolLoginFlowProvider);
    final wide = AppBreakpoints.isWide(context);
    final errorText =
        _localError ??
        (flow.error == null ? null : schoolErrorText(context, flow.error!));

    // A school was already resolved (e.g. the student typed a code, it
    // resolved, but they realize partway through this screen it's the
    // wrong one before moving on) -- offer the "not my school" link here
    // too, not just on later screens, so there is always a way out right
    // from the first step.
    final hasResolvedSchool = flow.schoolInfo != null;

    return SchoolStepLayout(
      title: l.schoolEntryTitle,
      prompt: l.schoolEntryPrompt,
      errorText: errorText,
      children: [
        SchoolCodeField(
          length: schoolCodeLength,
          initialValue: _digits,
          enabled: !flow.isLoading,
          // Editing freely: any box can be tapped and retyped, matching
          // CodeBoxInput's fixed "entire code cleared" bug (ticket 1) --
          // changing one digit no longer wipes the rest, so the student
          // really can go back and forth between boxes here.
          onChanged: (v) => setState(() => _digits = v),
          onSubmitted:
              _digits.length == schoolCodeLength ? _continue : null,
        ),
        SizedBox(height: wide ? 32 : 16),
        schoolPrimaryButton(
          desktop: wide,
          label: l.buttonContinue,
          loading: flow.isLoading,
          onPressed: _digits.length == schoolCodeLength ? _continue : null,
        ),
        if (hasResolvedSchool) ...[
          SizedBox(height: wide ? 24 : 20),
          SchoolTextLink(
            label: l.schoolSwitchSchool,
            onPressed: flow.isLoading ? null : _notMySchool,
          ),
        ],
      ],
    );
  }
}