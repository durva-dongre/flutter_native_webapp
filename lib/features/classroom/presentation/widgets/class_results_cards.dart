import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../../../shared/widgets/app_header.dart' show ActivityPointsCoin;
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

  /// The sad TAP Buddy. The class screen loads it early: with no internet the
  /// browser cannot fetch it any more.
  static const art = 'assets/class-screen/offline-buddy.png';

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
              art,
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
                art,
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
    this.addLabel,
    this.laterLabel,
  });

  final VoidCallback onAdd;
  final VoidCallback onLater;

  /// Figma S-08: the labels of the ask after the quiz ("Not today" has no arrow).
  final String? addLabel;
  final String? laterLabel;

  @override
  Widget build(BuildContext context) {
    final wide = AppBreakpoints.isWide(context);
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashedUploadBox(
          wide: wide,
          child: Column(
            children: [
              const UploadBadge(),
              const SizedBox(height: 12),
              // Figma S-08: the button fits its label, 80 high, 18/24 medium.
              wide
                  ? UnconstrainedBox(
                      child: AppPrimaryButton(
                        label: addLabel ?? context.l10n.classAddMyWork,
                        onPressed: onAdd,
                        desktop: true,
                        labelStyle: AppText.label(
                          color: Colors.white,
                        ).copyWith(fontSize: 18, height: 24 / 18),
                      ),
                    )
                  : AppPrimaryButton(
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
        if (laterLabel != null && wide)
          Align(
            alignment: Alignment.centerLeft,
            child: AppTonalButton(
              label: laterLabel!,
              onPressed: onLater,
              desktop: true,
              height: 48,
            ),
          )
        else
          ClassDoLaterButton(onPressed: onLater),
      ],
    );
    if (!wide) return column;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: column,
      ),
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
    if (AppBreakpoints.isWide(context)) return _wide(context);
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

extension on ClassYouWonCard {
  // Figma C27 (2189:11744): a grey bubble 440 wide, corners 20/20/20/1, padding
  // 12/16/32. Inside: a white 408 wide card with the art (455 high) and the
  // "Activity Points" row with a white 80 pill. Figma has no Continue button; the
  // 440×80 one is kept so the child can go on (noted in figma-ui-gaps.md).
  Widget _wide(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              key: const ValueKey('you-won-bubble'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              decoration: const BoxDecoration(
                color: Color(0xFFEEEEF1),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(1),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    height: 455,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Image.asset(
                      image,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: AppText.label(
                              color: AppTheme.textColor,
                            ).copyWith(fontSize: 18, height: 24 / 18),
                          ),
                        ),
                        Container(
                          width: 80,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$points',
                                style: AppText.body(
                                  color: AppTheme.textColor,
                                ).copyWith(fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(width: 4),
                              const ActivityPointsCoin(size: 24),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppPrimaryButton(
              label: buttonLabel,
              onPressed: onContinue,
              desktop: true,
              labelStyle: AppText.label(
                color: Colors.white,
              ).copyWith(fontSize: 18, height: 24 / 18),
            ),
          ],
        ),
      ),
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
    // Desktop (Figma C26, C27): left aligned, 360×80 and 48 high like the others.
    if (AppBreakpoints.isWide(context)) {
      return Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppPrimaryButton(
                label: primaryLabel,
                onPressed: onPrimary,
                desktop: true,
                labelStyle: AppText.label(
                  color: Colors.white,
                ).copyWith(fontSize: 18, height: 24 / 18),
              ),
              if (secondaryLabel != null) ...[
                const SizedBox(height: 12),
                AppTonalButton(
                  label: secondaryLabel!,
                  onPressed: onSecondary,
                  desktop: true,
                  height: 48,
                ),
              ],
            ],
          ),
        ),
      );
    }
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
