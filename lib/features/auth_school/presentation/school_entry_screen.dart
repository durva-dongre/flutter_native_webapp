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
class SchoolEntryScreen extends ConsumerStatefulWidget {
  const SchoolEntryScreen({this.schoolId, super.key});

  /// A code from the address (`/school?school_id=...`), if there is one. May
  /// or may not already carry the "SC" prefix -- stripped before it's shown.
  final String? schoolId;

  @override
  ConsumerState<SchoolEntryScreen> createState() => _SchoolEntryScreenState();
}

class _SchoolEntryScreenState extends ConsumerState<SchoolEntryScreen> {
  String _digits = '';
  String? _localError;

  /// True while checking for a saved session from an earlier sign-in on
  /// this device. There is nothing to show yet -- either the next screen is
  /// reached right away, or the code form appears.
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    _digits = _stripPrefix(widget.schoolId);
    _init();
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
      // stop (SL-10) as a restored session, before the class code step --
      // this used to push straight to schoolClassSelect, skipping it.
      context.push(AppRoutes.schoolWelcome);
    }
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

    return SchoolStepLayout(
      title: l.schoolEntryTitle,
      prompt: l.schoolEntryPrompt,
      errorText: errorText,
      children: [
        SchoolCodeField(
          length: schoolCodeLength,
          initialValue: _digits,
          enabled: !flow.isLoading,
          onChanged: (v) => setState(() => _digits = v),
        ),
        SizedBox(height: wide ? 32 : 16),
        schoolPrimaryButton(
          desktop: wide,
          label: l.buttonContinue,
          loading: flow.isLoading,
          onPressed: _digits.length == schoolCodeLength ? _continue : null,
        ),
      ],
    );
  }
}