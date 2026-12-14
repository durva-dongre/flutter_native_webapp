import '../../../shared/text/first_name.dart';
import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/profile/profile_provider.dart';
import '../../../shared/widgets/app_primary_button.dart';
import '../../../shared/widgets/auth_frame.dart';
import '../../../shared/widgets/tap_buddy_disc.dart';

class WelcomeBackScreen extends ConsumerStatefulWidget {
  const WelcomeBackScreen({super.key, this.onDone});

  final VoidCallback? onDone;

  @override
  ConsumerState<WelcomeBackScreen> createState() => _WelcomeBackScreenState();
}

class _WelcomeBackScreenState extends ConsumerState<WelcomeBackScreen> {
  void _goHome() {
    widget.onDone?.call();
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final activeProfileAsync = ref.watch(activeProfileProvider);
    // The class comes with the login (copy sheet TXT-0113); without it the
    // heading has no class line.
    final grade = activeProfileAsync.valueOrNull?.grade?.trim() ?? '';
    final studentName = firstName(
      activeProfileAsync.valueOrNull?.studentName,
      fallback: context.l10n.welcomeThere,
    );
    // One heading with both lines, as in the design (M-F1-04, F1-04).
    final heading = grade.isEmpty
        ? context.l10n.welcomeHeadingNoClass(studentName)
        : context.l10n.welcomeHeading(studentName, grade);
    final wide = AppBreakpoints.isWide(context);

    return AuthFrame(
      child: SizedBox(
        width: wide ? 461 : double.infinity,
        child: Column(
          children: [
            TapBuddyDisc(size: wide ? 438 : 240),
            SizedBox(height: wide ? 45 : 16),
            Text(
              heading,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: wide ? 28 : 24,
                height: wide ? 36 / 28 : 32 / 24,
                letterSpacing: wide ? -0.14 : 0,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1C1C21),
              ),
            ),
            SizedBox(height: wide ? 30 : 16),
            AppPrimaryButton(
              desktop: wide,
              tall: true,
              label: context.l10n.buttonContinue,
              onPressed: _goHome,
            ),
          ],
        ),
      ),
    );
  }
}
