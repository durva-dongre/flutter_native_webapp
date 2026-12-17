import 'package:flutter/material.dart';

import '../../../../core/theme/app_text.dart';
import '../../../../l10n/l10n.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_theme.dart';
import '../../providers/reveal_asset_resolver.dart';
import 'picture_quarters.dart';
import '../../../../shared/widgets/app_primary_button.dart';

class ClassContinueBar extends StatelessWidget {
  const ClassContinueBar({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    // Desktop (Figma C05, 2189:11800): no bar; a 440 x 80 button under the chat.
    if (AppBreakpoints.isWide(context)) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 440,
          child: AppPrimaryButton(
            label: context.l10n.buttonContinue,
            onPressed: onContinue,
            desktop: true,
            labelStyle: GoogleFonts.inter(
              fontSize: 18,
              height: 24 / 18,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
          ),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: AppPrimaryButton(
            label: context.l10n.buttonContinue,
            onPressed: onContinue,
          ),
        ),
      ),
    );
  }
}

class ClassNoActivityBody extends StatelessWidget {
  const ClassNoActivityBody({
    super.key,
    required this.unitIndex,
    required this.onHome,
  });

  final int unitIndex;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF6F6F9),
      width: double.infinity,
      height: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showRail = constraints.maxWidth >= 640;
          final message = Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.classDidWell,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.l10n.classFinishedForNow,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppTheme.subheadingColor,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: 220,
                    child: AppPrimaryButton(
                      label: context.l10n.classBackHome,
                      onPressed: onHome,
                    ),
                  ),
                ],
              ),
            ),
          );

          if (!showRail) return message;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: message),
              SizedBox(
                width: 220,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 20, 16, 20),
                  child: ClassRevealRail(
                    unitIndex: unitIndex,
                    revealProgress: 1,
                    studentName: null,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ClassRevealRail extends StatelessWidget {
  const ClassRevealRail({
    super.key,
    required this.unitIndex,
    required this.revealProgress,
    required this.studentName,
  });

  final int unitIndex;
  final double revealProgress;
  final String? studentName;

  @override
  Widget build(BuildContext context) {
    final progress = revealProgress.clamp(0.0, 1.0);
    final revealed = progress >= 1;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: const BoxDecoration(color: Colors.white),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F6E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 15,
                  color: AppTheme.successGreen,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.classTodaysPicture,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            revealed
                ? context.l10n.classPanelComplete
                : context.l10n.classPanelPieces0,
            style: GoogleFonts.inter(
              fontSize: 12,
              height: 1.4,
              color: AppTheme.subheadingColor,
            ),
          ),
          const SizedBox(height: 12),
          _RevealImage(
            unitIndex: unitIndex,
            revealProgress: progress,
            height: 150,
          ),
        ],
      ),
    );
  }
}

/// The picture, revealed as far as [revealProgress] (0 to 1).
class ClassRevealPicture extends StatelessWidget {
  const ClassRevealPicture({
    super.key,
    required this.unitIndex,
    required this.revealProgress,
    this.height = 240,
  });

  final int unitIndex;
  final double revealProgress;
  final double height;

  @override
  Widget build(BuildContext context) => _RevealImage(
    unitIndex: unitIndex,
    revealProgress: revealProgress,
    height: height,
  );
}

/// The "Today's picture" sheet (design M-C26b): the picture in quarters, 4
/// progress bars, and a line that says how far the student is. It opens by
/// itself when the 4th piece unlocks, and when the student taps the badge.
Future<void> showRevealSheet(
  BuildContext context, {
  required int unitIndex,
  required int pieces,
  String? asset,
}) {
  final n = pieces.clamp(0, 4);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.classTodaysPicture,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textColor,
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 240,
                child: asset != null
                    ? PictureQuarters(asset: asset, pieces: n, radius: 20)
                    : FutureBuilder<String>(
                        future: RevealAssetResolver.resolve(unitIndex),
                        builder: (context, snapshot) => PictureQuarters(
                          asset: snapshot.data,
                          pieces: n,
                          radius: 20,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: SizedBox(
                width: 240,
                child: Row(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          key: ValueKey(
                            'picture-bar-$i-${i < n ? 'on' : 'off'}',
                          ),
                          height: 4,
                          decoration: BoxDecoration(
                            color: i < n
                                ? AppTheme.buttonColor
                                : const Color(0xFFE4E4FB),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              n >= 4
                  ? context.l10n.classPictureFullTitle
                  : context.l10n.classPicturePartTitle(n),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              n >= 4
                  ? context.l10n.classPictureFullBody
                  : context.l10n.classPicturePartBody,
              textAlign: TextAlign.center,
              style: AppText.bodyLarge(color: AppTheme.subheadingColor),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RevealImage extends StatelessWidget {
  const _RevealImage({
    required this.unitIndex,
    required this.revealProgress,
    this.height = 150,
  });

  final int unitIndex;
  final double revealProgress;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: RevealAssetResolver.resolve(unitIndex),
      builder: (context, snapshot) => Center(
        child: SizedBox(
          width: height,
          child: PictureQuarters(
            asset: snapshot.data,
            pieces: (revealProgress.clamp(0.0, 1.0) * 4).round(),
          ),
        ),
      ),
    );
  }
}
