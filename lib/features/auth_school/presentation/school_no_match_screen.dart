import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../l10n/l10n.dart';
import 'school_navigation.dart' show schoolEntryFreshUri;
import 'school_widgets.dart';

/// The terminal state when a student's name cannot be found anywhere at the
/// school. `/school/no-match`.
///
/// Replaces the old "add yourself" register screen -- that self-registration
/// endpoint no longer exists server-side, so there is no self-registration
/// path left at all (v5). A static, translated message rather than a dead end: tells the
/// student to ask their teacher, and offers to try the name search again
/// (e.g. a typo) or go back to a different class code, rather than leaving
/// them stuck on a screen with nothing to do.
///
/// BUG FIX (navigation-loop fix): "Wrong school?" here used to
/// `context.go(AppRoutes.school)` after forgetting the session, which on a
/// device with a saved session elsewhere (unlikely from this exact screen,
/// but possible if sessions are shared/restored across tabs) would
/// auto-restore and bounce past the code screen. Now routes through
/// `schoolEntryFreshUri()` like every other "wrong school" link in the flow.
class SchoolNoMatchScreen extends ConsumerWidget {
  const SchoolNoMatchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final wide = AppBreakpoints.isWide(context);

    return SchoolFlowGuard(
      ready: ref.watch(schoolLoginFlowProvider).selectedClass != null,
      child: SchoolStepLayout(
        title: l.schoolNoMatchTitle,
        prompt: l.schoolNoMatchBody,
        children: [
          schoolPrimaryButton(
            desktop: wide,
            label: l.schoolTryAnotherName,
            onPressed: () => context.pop(),
          ),
          SizedBox(height: wide ? 24 : 20),
          SchoolTextLink(
            label: l.schoolSwitchSchool,
            onPressed: () async {
              await ref.read(schoolLoginFlowProvider.notifier).forgetSchool();
              if (context.mounted) context.go(schoolEntryFreshUri());
            },
          ),
        ],
      ),
    );
  }
}