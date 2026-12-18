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
      setState(() => _localError = context.l10n.schoolFieldRequired);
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
    // place (SL-20a); anything else falls through to the generic banner.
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
    if (mounted) context.go(AppRoutes.school);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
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
            SchoolClassConfirmCard(schoolClass: resolved),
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