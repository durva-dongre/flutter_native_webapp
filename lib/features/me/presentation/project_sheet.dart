import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/me/my_projects.dart';
import '../../../domain/progress/progress_models.dart';
import '../../../domain/submission/feedback_state.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_header.dart' show PointsCoin;
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_primary_button.dart';
import '../project_text.dart';
import 'project_chip.dart';
import 'project_points.dart';

const _secondary = Color(0xFF6E6E7A);

/// One project in a bottom sheet (design M-ME-01, "project tapped"): its name,
/// how it stands, when it was sent, the work, and what TAP Buddy thinks. Work
/// that was not right also gets a warning and "Send again". It is the one place
/// to see all of it: before (8 Dec) a sheet led to a page by "See my work", and
/// the product team wanted to save the two taps.
class ProjectSheet extends StatelessWidget {
  const ProjectSheet({
    required this.project,
    required this.onSendAgain,
    required this.onClose,
    this.rules = const PointRules(),
    this.wide = false,
    super.key,
  });

  /// Desktop (Figma ME-01 overlays): the content of a centred 720 dialog.
  final bool wide;

  final MyProject project;
  final VoidCallback onSendAgain;
  final VoidCallback onClose;

  /// The server's point rules: a valid work earns [PointRules.reviewValid].
  final PointRules rules;

  String? _sent(BuildContext context) {
    final at = project.createdAt;
    if (at == null) return null;
    final locale = Localizations.localeOf(context).toString();
    try {
      return DateFormat('d MMM, h:mm a', locale).format(at.toLocal());
    } catch (_) {
      return DateFormat('d MMM, h:mm a').format(at.toLocal());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sent = _sent(context);
    final finished = finishedPointsText(l, project, rules.reviewValid);
    final url = project.viewUrl;
    final notRight = project.stage == FeedbackStage.notValid;
    final pending = project.stage == FeedbackStage.waiting;
    final thinks = switch (project.stage) {
      FeedbackStage.waiting => l.projectThinksWaiting,
      _ => project.detailOf(l),
    };
    if (wide) {
      return _wideBody(context, sent, finished, thinks, pending, notRight);
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The content scrolls when the window is short; "Send again" below it
            // always stays in view (product bug #7).
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(project.unitName, style: AppText.title()),
                        ),
                        IconButton(
                          tooltip: l.galleryClose,
                          onPressed: onClose,
                          icon: const Icon(Icons.close_rounded),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFF0F0F4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ProjectChip(project),
                    ),
                    const SizedBox(height: 8),
                    // Figma "Byline": a clock, the date, and for a finished project
                    // "· coin +N points"; a pending project has the points row below.
                    if (sent != null)
                      Row(
                        children: [
                          const AppIcon(
                            AppIcons.clock,
                            size: 18,
                            color: _secondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l.projectShared(sent),
                            style: AppText.body(color: _secondary),
                          ),
                          if (finished != null) ...[
                            const SizedBox(width: 8),
                            Text('·', style: AppText.body(color: _secondary)),
                            const SizedBox(width: 8),
                            const PointsCoin(size: 18),
                            const SizedBox(width: 8),
                            Text(
                              finished,
                              style: AppText.body(color: _secondary),
                            ),
                          ],
                        ],
                      ),
                    if (pending) ...[
                      SizedBox(height: sent != null ? 4 : 0),
                      ProjectPoints(project),
                    ],
                    const SizedBox(height: 16),
                    Container(
                      key: const ValueKey('project-photo'),
                      height: 180, // Figma "Photo"
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEEEF1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: url == null
                          ? const Icon(Icons.image_outlined, size: 36)
                          : Image.network(
                              url,
                              webHtmlElementStrategy:
                                  WebHtmlElementStrategy.fallback,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.image_outlined, size: 36),
                            ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: AppTheme.borderColor),
                    const SizedBox(height: 14),
                    Text(l.projectThinks, style: AppText.heading()),
                    const SizedBox(height: 6),
                    Text(thinks, style: AppText.body()),
                    if (notRight) ...[
                      const SizedBox(height: 14),
                      // Figma "Caution": the points only come with a photo or a video.
                      Container(
                        key: const ValueKey('caution-box'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFCEFD6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF9A5B00)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const AppIcon(
                              AppIcons.warning,
                              size: 24,
                              color: Color(0xFF9A5B00),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                rules.reviewValid > 0
                                    ? l.projectWarningPoints(rules.reviewValid)
                                    : l.projectWarning,
                                style: AppText.body(
                                  color: const Color(0xFF9A5B00),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (notRight) ...[
              const SizedBox(height: 14),
              AppPrimaryButton(
                label: l.projectSendAgain,
                onPressed: onSendAgain,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Figma ME-01 "Submission detail overlay": 720 wide, radius 24, padding
  /// 40 / 24 / 32, gap 20; title 28 / 36 with the chip on one line, the byline
  /// 14 / 20, the picture 360 high, "TAP Buddy thinks" 22 / 32 and text 18 / 27.
  Widget _wideBody(
    BuildContext context,
    String? sent,
    String? finished,
    String thinks,
    bool pending,
    bool notRight,
  ) {
    final l = context.l10n;
    final url = project.viewUrl;
    TextStyle byline() => AppText.body(color: _secondary);
    return Container(
      key: const ValueKey('project-dialog'),
      width: 720,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x29000000),
            blurRadius: 24,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 24, 40, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                project.unitName,
                                style: AppText.title().copyWith(
                                  fontSize: 28,
                                  height: 36 / 28,
                                  letterSpacing: -0.14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ProjectChip(project, wide: true),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // The date, and "· coin +N points" or "Points after feedback".
                        Row(
                          children: [
                            if (sent != null) ...[
                              const AppIcon(
                                AppIcons.clock,
                                size: 18,
                                color: _secondary,
                              ),
                              const SizedBox(width: 8),
                              Text(l.projectShared(sent), style: byline()),
                            ],
                            if (finished != null || pending) ...[
                              if (sent != null) ...[
                                const SizedBox(width: 8),
                                Text('·', style: byline()),
                                const SizedBox(width: 8),
                              ],
                              const PointsCoin(size: 18),
                              const SizedBox(width: 8),
                              Text(
                                finished ?? l.mePointsAfterFeedback,
                                style: byline(),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 20),
                        Container(
                          key: const ValueKey('project-photo'),
                          height: 360,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEEEF1),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: url == null
                              ? const Icon(Icons.image_outlined, size: 48)
                              : Image.network(
                                  url,
                                  webHtmlElementStrategy:
                                      WebHtmlElementStrategy.fallback,
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.image_outlined,
                                    size: 48,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 20),
                        const Divider(height: 1, color: AppTheme.borderColor),
                        const SizedBox(height: 20),
                        Text(
                          l.projectThinks,
                          style: AppText.heading().copyWith(
                            fontSize: 22,
                            height: 32 / 22,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          thinks,
                          style: AppText.bodyLarge().copyWith(
                            fontSize: 18,
                            height: 27 / 18,
                          ),
                        ),
                        if (notRight) ...[
                          const SizedBox(height: 20),
                          Container(
                            key: const ValueKey('caution-box'),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFCEFD6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF9A5B00),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const AppIcon(
                                  AppIcons.warning,
                                  size: 24,
                                  color: Color(0xFF9A5B00),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    rules.reviewValid > 0
                                        ? l.projectWarningPoints(
                                            rules.reviewValid,
                                          )
                                        : l.projectWarning,
                                    style: AppText.bodyLarge(
                                      color: const Color(0xFF9A5B00),
                                    ).copyWith(fontSize: 18, height: 27 / 18),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (notRight) ...[
                  const SizedBox(height: 20),
                  AppPrimaryButton(
                    desktop: true,
                    labelStyle: AppText.label(color: Colors.white).copyWith(
                      fontSize: 18,
                      height: 24 / 18,
                      fontWeight: FontWeight.w500,
                    ),
                    label: l.projectSendAgain,
                    onPressed: onSendAgain,
                  ),
                ],
              ],
            ),
          ),
          // Figma "Close": 44, top right.
          Positioned(
            top: 16,
            right: 8,
            child: IconButton(
              key: const ValueKey('project-dialog-close'),
              tooltip: l.galleryClose,
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                fixedSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
