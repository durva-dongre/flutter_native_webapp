import 'package:flutter/material.dart';

import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/gallery/gallery_models.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_primary_button.dart';
import '../../../shared/widgets/app_tonal_button.dart';
import '../../../shared/widgets/dashed_upload_box.dart';

/// The body of the Gallery tab (R-6; design M-GA-01 and M-GA-02): the logos and
/// the current activity, the student's own work, and a grid of other students'
/// valid work with the short name (R-59, tracker 11), "Load more" and a way into the
/// viewer. It takes plain data so it is easy to test. There is no time-left
/// pill in v1 (R-72), and the "+25" pill of the design waits for the points
/// of the activity.
/// Figma text-secondary and text-accent.
const _secondary = Color(0xFF6E6E7A);
const _accent = Color(0xFF3E3EA8);

class GalleryView extends StatelessWidget {
  const GalleryView({
    required this.activityTitle,
    required this.ownWorkUrl,
    required this.shared,
    required this.items,
    required this.loading,
    required this.failed,
    required this.hasMore,
    required this.loadingMore,
    required this.moreFailed,
    required this.onShare,
    required this.onLoadMore,
    required this.onRetry,
    required this.onOpen,
    this.shareBonus = 0,
    this.activityPoints = 0,
    this.ownName,
    this.grade,
    super.key,
  });

  final String? activityTitle;

  /// A link to the student's own work, when it is known.
  final String? ownWorkUrl;
  final bool shared;

  /// The student's own name and class (for "Aarav Kumar (You)" and the line
  /// under "From TAP students like you").
  final String? ownName;
  final String? grade;
  final List<GalleryItem> items;
  final bool loading;
  final bool failed;
  final bool hasMore;
  final bool loadingMore;
  final bool moreFailed;
  final VoidCallback onShare;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
  final void Function(int index) onOpen;

  /// The points the Worker gives for the first work of an activity. 0: not known.
  final int shareBonus;

  /// What the whole activity can earn (video, work, review, quiz). 0: not known.
  final int activityPoints;

  @override
  Widget build(BuildContext context) {
    if (AppBreakpoints.isWide(context)) return _wide(context);
    final grade = this.grade?.trim() ?? '';
    return Column(
      children: [
        _Top(activityTitle: activityTitle, points: activityPoints),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Row(
                children: [
                  Expanded(child: _Title(context.l10n.galleryYourSubmission)),
                  if (shared) const _SharedChip(),
                ],
              ),
              const SizedBox(height: 12),
              _OwnWork(
                url: ownWorkUrl,
                shared: shared,
                name: ownName,
                shareBonus: shareBonus,
                onShare: onShare,
              ),
              const SizedBox(height: 24),
              _Title(context.l10n.galleryFromStudents),
              if (grade.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  context.l10n.galleryFromStudentsSub(grade),
                  style: AppText.caption(color: _secondary),
                ),
              ],
              const SizedBox(height: 12),
              ..._grid(context),
            ],
          ),
        ),
      ],
    );
  }

  // Desktop (Figma GA-01 2189:13223 and GA-02 2189:13182, 1440): a white sticky
  // header, then a 1136 column: "Your submission", "From TAP students like you"
  // and a grid of 3 (362 x 332 cards, 24 apart), "Load more" under it.
  Widget _wide(BuildContext context) {
    final grade = this.grade?.trim() ?? '';
    final title = _wideTitle;
    return Column(
      children: [
        _TopWide(
          activityTitle: activityTitle,
          points: activityPoints,
          shared: shared,
          onShare: onShare,
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1136 + 64),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(32, 40, 32, 64),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final col = (box.maxWidth - 48) / 3;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.galleryYourSubmission,
                            style: title,
                          ),
                          const SizedBox(height: 16),
                          if (shared)
                            SizedBox(
                              width: col,
                              child: _WideCard(
                                key: const ValueKey('own-work-card'),
                                initials: initialsOf((ownName ?? '').trim()),
                                name: context.l10n.galleryYouSuffix(
                                  (ownName ?? '').trim(),
                                ),
                                you: true,
                                image: ownWorkUrl == null
                                    ? const _ImagePlaceholder()
                                    : _networkImage(ownWorkUrl!),
                              ),
                            )
                          else
                            _SharePromptWide(
                              body: shareBonus > 0
                                  ? context.l10n.galleryNotHerePoints(
                                      shareBonus,
                                    )
                                  : context.l10n.galleryNotHereBody,
                              onShare: onShare,
                            ),
                          const SizedBox(height: 40),
                          Text(context.l10n.galleryFromStudents, style: title),
                          if (grade.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.galleryFromStudentsSub(grade),
                              style: AppText.body(color: _secondary),
                            ),
                          ],
                          const SizedBox(height: 16),
                          ..._gridWide(context, col),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Figma Desktop/Heading: 22 / 32 semibold.
  static final _wideTitle = AppText.heading().copyWith(
    fontSize: 22,
    height: 32 / 22,
  );

  List<Widget> _gridWide(BuildContext context, double col) {
    if (loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 30),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (failed) {
      return [
        _Message(context.l10n.galleryLoadFailed),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: AppTonalButton(
            label: context.l10n.buttonTryAgain,
            onPressed: onRetry,
            desktop: true,
          ),
        ),
      ];
    }
    if (items.isEmpty) return [_Message(context.l10n.galleryEmpty)];
    return [
      Wrap(
        spacing: 24,
        runSpacing: 24,
        children: [
          for (var i = 0; i < items.length; i++)
            SizedBox(
              width: col,
              child: Semantics(
                label: items[i].isVideo
                    ? context.l10n.galleryVideoBy(items[i].initials)
                    : context.l10n.galleryWorkBy(items[i].initials),
                button: true,
                child: _WideCard(
                  key: ValueKey('work-card-${items[i].submissionId}'),
                  initials: items[i].initials,
                  name: items[i].name,
                  onTap: () => onOpen(i),
                  image: items[i].isVideo
                      ? const Center(
                          child: Icon(
                            Icons.play_circle_fill_rounded,
                            size: 64,
                            color: AppTheme.buttonColor,
                          ),
                        )
                      : _networkImage(items[i].url),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      if (moreFailed) ...[
        _Message(context.l10n.galleryLoadMoreFailed),
        const SizedBox(height: 8),
      ],
      if (loadingMore)
        const Center(child: CircularProgressIndicator())
      else if (hasMore)
        Center(
          child: AppTonalButton(
            label: context.l10n.galleryLoadMore,
            onPressed: onLoadMore,
            desktop: true,
            height: 80,
          ),
        ),
    ];
  }

  Widget _networkImage(String url) => Image.network(
    url,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    errorBuilder: (_, _, _) => const _ImagePlaceholder(),
  );

  List<Widget> _grid(BuildContext context) {
    if (loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 30),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (failed) {
      return [
        _Message(context.l10n.galleryLoadFailed),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: onRetry,
          child: Text(context.l10n.buttonTryAgain),
        ),
      ];
    }
    if (items.isEmpty) {
      // shortcut: the curriculum team's example works (R-58) are not bundled
      // yet. Show them here when that content exists.
      return [_Message(context.l10n.galleryEmpty)];
    }
    return [
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          mainAxisExtent: 178,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) =>
            _Tile(item: items[i], onTap: () => onOpen(i)),
      ),
      const SizedBox(height: 16),
      if (moreFailed) ...[
        _Message(context.l10n.galleryLoadMoreFailed),
        const SizedBox(height: 8),
      ],
      if (loadingMore)
        const Center(child: CircularProgressIndicator())
      else if (hasMore)
        AppTonalButton(
          label: context.l10n.galleryLoadMore,
          onPressed: onLoadMore,
          height: 56,
        ),
    ];
  }
}

/// The white top of the page: the logos, "THIS WEEK'S ACTIVITY" and its name.
class _Top extends StatelessWidget {
  const _Top({required this.activityTitle, required this.points});

  final String? activityTitle;

  /// The points of this activity; 0 hides the pill.
  final int points;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PostOnboardingBrand(),
          if (activityTitle != null) ...[
            const SizedBox(height: 14),
            Text(
              context.l10n.galleryThisActivity,
              style: AppText.caption(color: _accent),
            ),
            const SizedBox(height: 2),
            Text(activityTitle!, style: AppText.heading()),
            // Figma M-GA-01: under the name, what this activity can give; no
            // countdown in v1 (R-72).
            if (points > 0) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: MetricPill(label: '+$points', activity: true),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppText.heading());
}

/// Figma "Shared Confirmation": a 36 high green pill with the success icon.
class _SharedChip extends StatelessWidget {
  const _SharedChip({this.wide = false});

  /// Figma 2189:13235: 40 high, 18 / 24 text, padding 12 and 14.
  final bool wide;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('shared-chip'),
    height: wide ? 40 : 36,
    padding: EdgeInsets.fromLTRB(12, 0, wide ? 14 : 12, 0),
    decoration: BoxDecoration(
      color: const Color(0xFFE4F5EA),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon(
          AppIcons.successSolid,
          size: 20,
          color: AppTheme.successGreen,
        ),
        const SizedBox(width: 6),
        Text(
          context.l10n.galleryYouShared,
          style: wide
              ? AppText.label(
                  color: const Color(0xFF1F7A49),
                ).copyWith(fontSize: 18, height: 24 / 18)
              : AppText.label(color: const Color(0xFF1F7A49)),
        ),
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppTheme.cardBackground,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Text(text, style: AppText.body(color: _secondary)),
  );
}

/// The round badge with the initials of a student (Figma "Avatar/mobile", 32).
class InitialsCircle extends StatelessWidget {
  const InitialsCircle(
    this.initials, {
    this.color = const Color(0xFFE8E8FB),
    super.key,
  });

  final String initials;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('initials-circle'),
    width: 32,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(initials, style: AppText.caption(color: _accent)),
  );
}

class _OwnWork extends StatelessWidget {
  const _OwnWork({
    required this.url,
    required this.shared,
    required this.name,
    required this.shareBonus,
    required this.onShare,
  });

  final String? url;
  final bool shared;
  final String? name;
  final int shareBonus;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    if (!shared) {
      // Design M-GA-02: a dashed box that says the work is not here yet.
      return DashedUploadBox(
        key: const ValueKey('own-work-empty'),
        child: Column(
          children: [
            const AppIcon(AppIcons.info, size: 24),
            const SizedBox(height: 8),
            Text(context.l10n.galleryNotHere, style: AppText.label()),
            const SizedBox(height: 4),
            Text(
              shareBonus > 0
                  ? context.l10n.galleryNotHerePoints(shareBonus)
                  : context.l10n.galleryNotHereBody,
              textAlign: TextAlign.center,
              style: AppText.caption(color: _secondary),
            ),
            const SizedBox(height: 16),
            AppPrimaryButton(
              label: context.l10n.galleryShareWork,
              onPressed: onShare,
              tall: true,
            ),
          ],
        ),
      );
    }
    final who = (name ?? '').trim();
    // Figma "Gallery Card/mobile": light purple with a purple border, radius 20,
    // padding 8, a 200 high picture (radius 14) and the student row.
    return Container(
      key: const ValueKey('own-work-card'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFE8E8FB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.buttonColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: const ValueKey('own-work-image'),
            height: 200,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFEEEEF1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: url != null
                ? Image.network(
                    url!,
                    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const _ImagePlaceholder(),
                  )
                : const _ImagePlaceholder(),
          ),
          if (who.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                InitialsCircle(initialsOf(who), color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.galleryYouSuffix(who),
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The picture box before the picture is there (Figma: the image icon).
class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) => const Center(
    child: AppIcon(AppIcons.image, size: 24, color: Color(0xFF9A9AA6)),
  );
}

/// Figma "Submission" tile: 178 high, radius 20, a 1 px border, padding 8, a 120
/// high picture (radius 14) and a 32 avatar.
class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.onTap});

  final GalleryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: item.isVideo
          ? context.l10n.galleryVideoBy(item.initials)
          : context.l10n.galleryWorkBy(item.initials),
      button: true,
      child: InkWell(
        key: ValueKey('work-card-${item.submissionId}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  key: ValueKey('tile-image-${item.submissionId}'),
                  width: double.infinity,
                  height: 120,
                  child: ColoredBox(
                    color: const Color(0xFFEEEEF1),
                    child: item.isVideo
                        ? const Center(
                            child: Icon(
                              Icons.play_circle_fill_rounded,
                              size: 44,
                              color: AppTheme.buttonColor,
                            ),
                          )
                        : Image.network(
                            item.url,
                            webHtmlElementStrategy:
                                WebHtmlElementStrategy.fallback,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const _ImagePlaceholder(),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  InitialsCircle(item.initials),
                  if (item.name.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Desktop sticky header (Figma 2189:13224): white, a 1 px line and a soft
/// shadow, 24 above and below. The logos, then the activity and, at the right,
/// the points pill and "You've shared" (or "Share your work"). No timer (R-72).
class _TopWide extends StatelessWidget {
  const _TopWide({
    required this.activityTitle,
    required this.points,
    required this.shared,
    required this.onShare,
  });

  final String? activityTitle;
  final int points;
  final bool shared;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('gallery-top-wide'),
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
        boxShadow: [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1136 + 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PostOnboardingBrand(wide: true),
                if (activityTitle != null) ...[
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.galleryThisActivity.toUpperCase(),
                              style: AppText.body(
                                color: _accent,
                              ).copyWith(fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              activityTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              // Figma Desktop/Title: 28 / 36 bold.
                              style: AppText.title().copyWith(
                                fontSize: 28,
                                height: 36 / 28,
                                letterSpacing: -0.14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (points > 0) ...[
                        const SizedBox(width: 12),
                        MetricPill(
                          label: context.l10n.homePointsPill(points),
                          activity: true,
                          wide: true,
                        ),
                      ],
                      const SizedBox(width: 12),
                      if (shared)
                        const _SharedChip(wide: true)
                      else
                        UnconstrainedBox(
                          child: AppPrimaryButton(
                            label: context.l10n.galleryShareWork,
                            onPressed: onShare,
                            desktop: true,
                            labelStyle: AppText.label(
                              color: Colors.white,
                            ).copyWith(fontSize: 18, height: 24 / 18),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma "Gallery Card/desktop" (2189:13248): 12 padding, 12 gap, a 254 high
/// picture (radius 14), then a 40 avatar and the name (18 / 24 medium). "You":
/// light purple with a 2 px purple border (2189:13242).
class _WideCard extends StatelessWidget {
  const _WideCard({
    required this.initials,
    required this.name,
    required this.image,
    this.you = false,
    this.onTap,
    super.key,
  });

  final String initials;
  final String name;
  final Widget image;
  final bool you;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: you ? const Color(0xFFE8E8FB) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: you ? AppTheme.buttonColor : AppTheme.borderColor,
          width: you ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              key: const ValueKey('wide-card-image'),
              height: 254,
              width: double.infinity,
              color: const Color(0xFFEEEEF1),
              child: image,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Container(
                  key: const ValueKey('wide-card-avatar'),
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: you ? Colors.white : const Color(0xFFE8E8FB),
                    shape: BoxShape.circle,
                  ),
                  child: Text(initials, style: AppText.body(color: _accent)),
                ),
                if (name.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label().copyWith(
                        fontSize: 18,
                        height: 24 / 18,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: card,
    );
  }
}

/// Figma "Share prompt" (2189:13198, GA-02): a grey dashed box, an info icon,
/// "Your work isn't here yet", the line and an 80 high tonal button.
class _SharePromptWide extends StatelessWidget {
  const _SharePromptWide({required this.body, required this.onShare});

  final String body;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return DashedUploadBox(
      key: const ValueKey('own-work-empty'),
      neutral: true,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            const AppIcon(AppIcons.info, size: 32),
            const SizedBox(height: 12),
            Text(
              context.l10n.galleryNotHere,
              style: AppText.label().copyWith(fontSize: 18, height: 24 / 18),
            ),
            const SizedBox(height: 12),
            Text(
              body,
              textAlign: TextAlign.center,
              style: AppText.body(color: _secondary),
            ),
            const SizedBox(height: 12),
            AppTonalButton(
              label: context.l10n.galleryShareWork,
              onPressed: onShare,
              desktop: true,
              height: 80,
            ),
          ],
        ),
      ),
    );
  }
}
