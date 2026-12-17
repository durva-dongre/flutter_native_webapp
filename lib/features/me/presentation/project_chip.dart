import 'package:flutter/material.dart';

import '../../../core/theme/app_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/me/my_projects.dart';
import '../../../domain/submission/feedback_state.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_icon.dart';
import '../project_text.dart';

/// The small state pill of a project (design M-ME-01): orange while the
/// feedback is pending, green when given, red when the work was not right.
/// Figma: 32 high, 18 medium text (16 on the phone), a 16 icon, padding 12 x 4.
class ProjectChip extends StatelessWidget {
  const ProjectChip(this.project, {this.wide = false, super.key});

  final MyProject project;

  /// Desktop (Figma ME-01 overlay): "Feedback given" has its check after the
  /// text; the warning icon is 18.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, asset) = switch (project.stage) {
      FeedbackStage.valid => (
        const Color(0xFFE7F7EE),
        AppTheme.successGreen,
        AppIcons.check,
      ),
      FeedbackStage.waiting => (
        const Color(0xFFFDEBD2),
        const Color(0xFFB26A00),
        AppIcons.clock,
      ),
      FeedbackStage.notValid => (
        const Color(0xFFFBE4E4),
        AppTheme.dangerText,
        AppIcons.warning,
      ),
      FeedbackStage.notSent => (
        const Color(0xFFEDEDF3),
        AppTheme.subheadingColor,
        null,
      ),
    };
    final size = wide && project.stage == FeedbackStage.notValid ? 18.0 : 16.0;
    final icon = asset == null
        ? Icon(Icons.circle_outlined, size: size, color: fg)
        : AppIcon(asset, size: size, color: fg);
    const gap = SizedBox(width: 4);
    return Container(
      key: const ValueKey('project-chip'),
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!(wide && project.stage == FeedbackStage.valid)) ...[icon, gap],
          // Phone: 16, so the long text keeps clear of the sheet edge (product
          // team, 17 Dec). Desktop keeps the Figma 18.
          Flexible(
            child: Text(
              project.labelOf(context.l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.heading(
                color: fg,
              ).copyWith(fontSize: wide ? 18 : 16, fontWeight: FontWeight.w500),
            ),
          ),
          if (wide && project.stage == FeedbackStage.valid) ...[gap, icon],
        ],
      ),
    );
  }
}
