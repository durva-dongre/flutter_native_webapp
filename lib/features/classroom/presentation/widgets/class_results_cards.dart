import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_text.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_tonal_button.dart';
import '../../../../shared/widgets/dashed_upload_box.dart';

/// Connection error (design M-C23): the sad TAP Buddy, what happened, Retry.
class ClassOfflineCard extends StatelessWidget {
  const ClassOfflineCard({
    super.key,
    required this.name,
    required this.onRetry,
  });

  final String name;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    // Desktop (Figma C23, 2189:11804): art circle 400, title 22 / 32 semibold,
    // hint 18 / 27, Retry 508 x 80 (20 / 30 regular), all centred.
    if (AppBreakpoints.isWide(context)) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const ValueKey('offline-art'),
            width: 400,
            height: 400,
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: const BoxDecoration(
              color: Color(0xFFE8E8FB),
              shape: BoxShape.circle,
            ),
            child: Image.asset(
              'assets/class-screen/offline-buddy.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.classOfflineTitle(name),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 22,
              height: 32 / 22,
              fontWeight: FontWeight.w600,
              color: AppTheme.textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.classOfflineHint,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 18,
              height: 27 / 18,
              color: AppTheme.subheadingColor,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 508,
            child: AppPrimaryButton(
              label: context.l10n.buttonRetry,
              onPressed: onRetry,
              desktop: true,
            ),
          ),
        ],
      );
    }

    // Figma M-C23: art circle 280, title Heading, hint Body, Retry 56.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              key: const ValueKey('offline-art'),
              width: 280,
              height: 280,
              decoration: const BoxDecoration(
                color: Color(0xFFE8E8FB),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Image.asset(
                'assets/class-screen/offline-buddy.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(context.l10n.classOfflineTitle(name), style: AppText.heading()),
          const SizedBox(height: 16),
          Text(
            context.l10n.classOfflineHint,
            style: AppText.body(color: AppTheme.subheadingColor),
          ),
          const SizedBox(height: 16),
          AppPrimaryButton(
            label: context.l10n.buttonRetry,
            onPressed: onRetry,
            tall: true,
          ),
        ],
      ),
    );
  }
}

/// "Please send it again" (design M-C25): the upload box and "I'll do it later".
class ClassResendCard extends StatelessWidget {
  const ClassResendCard({
    super.key,
    required this.onAdd,
    required this.onLater,
  });

  final VoidCallback onAdd;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashedUploadBox(
          child: Column(
            children: [
              const UploadBadge(),
              const SizedBox(height: 12),
              AppPrimaryButton(
                label: context.l10n.classAddMyWork,
                onPressed: onAdd,
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.classPhotoNeeded,
                style: AppText.body(color: AppTheme.subheadingColor),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClassDoLaterButton(onPressed: onLater),
      ],
    );
  }
}

/// "I'll do it later" under the upload box. Phone: full width, 56 high. Desktop
/// (Figma S-01, 2189:11380): as wide as its text, 48 high, at the left.
class ClassDoLaterButton extends StatelessWidget {
  const ClassDoLaterButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (AppBreakpoints.isWide(context)) {
      return Align(
        alignment: Alignment.centerLeft,
        child: AppTonalButton(
          label: context.l10n.classDoLater,
          trailing: Icons.arrow_forward_rounded,
          desktop: true,
          onPressed: onPressed,
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: AppTonalButton(
        label: context.l10n.classDoLater,
        height: 56,
        trailing: Icons.arrow_forward_rounded,
        onPressed: onPressed,
      ),
    );
  }
}

/// The picture and the points of a valid work (design M-C27), then Continue.
class ClassYouWonCard extends StatelessWidget {
  const ClassYouWonCard({
    super.key,
    required this.image,
    required this.label,
    required this.points,
    required this.buttonLabel,
    required this.onContinue,
  });

  final String image;
  final String label;
  final int points;
  final String buttonLabel;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.classroomMessageSurface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 240,
                child: Image.asset(
                  image,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: Text(label, style: AppText.labelLarge())),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Text('$points', style: AppText.labelLarge()),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppPrimaryButton(label: buttonLabel, onPressed: onContinue, tall: true),
      ],
    );
  }
}

/// Buttons only, under the bubbles: the main choice and an optional second one.
class ClassChoiceButtons extends StatelessWidget {
  const ClassChoiceButtons({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppPrimaryButton(label: primaryLabel, onPressed: onPrimary),
        if (secondaryLabel != null) ...[
          const SizedBox(height: 8),
          AppTonalButton(label: secondaryLabel!, onPressed: onSecondary),
        ],
      ],
    );
  }
}
