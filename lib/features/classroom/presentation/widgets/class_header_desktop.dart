import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/app_header.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/dashed_circle.dart';
import '../../models/activity_step.dart';

/// The Class header on desktop (Figma "Class Header desktop", 2189:11796): one
/// white bar, 120 at the sides and 16 above and below. Back button on the left,
/// then the activity name (start) or the 4 step tracker (later steps), and on the
/// right the points, "Ask TAP Buddy" and the co-brand lockup.
class ClassHeaderDesktop extends StatelessWidget {
  const ClassHeaderDesktop({
    required this.title,
    required this.points,
    required this.stepState,
    required this.showSteps,
    required this.onBack,
    required this.onAskTap,
    this.onStepTap,
    super.key,
  });

  final String title;
  final int points;
  final ActivityStepBarState stepState;

  /// False on the start page: the name shows, with no points and no tracker.
  final bool showSteps;
  final VoidCallback onBack;
  final VoidCallback onAskTap;
  final ValueChanged<ActivityStep>? onStepTap;

  static const _purple = Color(0xFF5B5BD6);
  static const _accent = Color(0xFF3E3EA8);
  static const _grey = Color(0xFF6E6E7A);

  static TextStyle _label(Color c) => GoogleFonts.inter(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: c,
  );

  String _stepLabel(BuildContext context, ActivityStep s) => switch (s) {
    ActivityStep.watch => context.l10n.classStepWatch,
    ActivityStep.make =>
      stepState.skipped.contains(s)
          ? context.l10n.classStepMakeLater
          : context.l10n.classStepMake,
    ActivityStep.quiz => context.l10n.classStepQuiz,
    ActivityStep.results => context.l10n.classStepResults,
  };

  Widget _step(BuildContext context, ActivityStep s, int n) {
    final done = stepState.done.contains(s);
    final skipped = stepState.skipped.contains(s);
    final current = stepState.current == s;
    final kind = done
        ? 'done'
        : skipped
        ? 'skipped'
        : (current ? 'current' : 'todo');
    // shortcut: no desktop frame for "Make later"; it keeps the phone's amber
    // dashed dot at 28 until the product team sends one.
    final Widget dot = skipped
        ? DashedCircle(
            size: 28,
            color: const Color(0xFFE8A13B),
            fill: const Color(0xFFFCEFD6),
            child: Text(
              '$n',
              style: _label(const Color(0xFF9A5B00)).copyWith(fontSize: 13),
            ),
          )
        : Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? _purple
                  : current
                  ? const Color(0xFFE8E8FB)
                  : const Color(0xFFEEEEF1),
              border: current ? Border.all(color: _purple, width: 2) : null,
            ),
            child: done
                ? const AppIcon(AppIcons.check, size: 16, color: Colors.white)
                : Text(
                    '$n',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: current ? _accent : _grey,
                    ),
                  ),
          );
    final tap = onStepTap;
    return GestureDetector(
      key: ValueKey('step-${s.name}-$kind'),
      behavior: HitTestBehavior.opaque,
      onTap: tap != null && (done || current || skipped) ? () => tap(s) : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dot,
          const SizedBox(width: 8),
          Text(
            _stepLabel(context, s),
            style: _label(
              skipped
                  ? const Color(0xFF9A5B00)
                  : done
                  ? AppTheme.textColor
                  : current
                  ? _accent
                  : _grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tracker(BuildContext context) {
    const steps = ActivityStep.values;
    return Container(
      key: const ValueKey('class-tracker'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.appBackground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            _step(context, steps[i], i + 1),
            if (i < steps.length - 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Container(
                  key: ValueKey('step-connector-$i'),
                  width: 24,
                  height: 2,
                  color:
                      stepState.done.contains(steps[i]) ||
                          stepState.skipped.contains(steps[i])
                      ? _purple
                      : AppTheme.borderColor,
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('class-header-desktop'),
    padding: const EdgeInsets.symmetric(horizontal: 120, vertical: 16),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
    ),
    child: Row(
      children: [
        GestureDetector(
          key: const ValueKey('class-back'),
          onTap: onBack,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFEEEEF1),
              shape: BoxShape.circle,
            ),
            child: const AppIcon(
              AppIcons.arrowLeft,
              size: 24,
              color: AppTheme.textColor,
            ),
          ),
        ),
        if (showSteps)
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [_tracker(context)],
            ),
          )
        else
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 119),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 20,
                  height: 30 / 20,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textColor,
                ),
              ),
            ),
          ),
        if (showSteps) ...[
          MetricPill(label: '$points', wide: true),
          const SizedBox(width: 12),
          Container(width: 1, height: 18, color: const Color(0xFFC3C3CC)),
          const SizedBox(width: 12),
        ],
        AskTapButton(onPressed: onAskTap, wide: true),
        const SizedBox(width: 12),
        Container(width: 1, height: 40, color: AppTheme.borderColor),
        const SizedBox(width: 12),
        const PostOnboardingBrand(wide: true),
      ],
    ),
  );
}
