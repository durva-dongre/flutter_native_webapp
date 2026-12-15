import 'package:flutter/material.dart';
import '../../core/theme/app_breakpoints.dart';
import '../../l10n/l10n.dart';

import '../../core/theme/app_text.dart';
import '../../core/theme/app_theme.dart';
import 'app_icon.dart';
import '../../domain/gallery/gallery_models.dart';
import 'app_primary_button.dart';

/// Figma text-secondary and text-accent.
const _secondary = Color(0xFF6E6E7A);
const _accent = Color(0xFF3E3EA8);

/// Opens the viewer. Phone: a full page. Desktop (Figma GA-03, 2189:13136): a
/// card over a scrim, with the arrows beside it.
Future<void> openGalleryViewer(
  BuildContext context, {
  required List<GalleryItem> items,
  required int initialIndex,
  required bool canShare,
  required VoidCallback onShare,
  required void Function(String url) onOpenVideo,
  int shareBonus = 0,
}) {
  if (AppBreakpoints.isWide(context)) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x80000000),
      builder: (dialog) => _WideViewer(
        items: items,
        initialIndex: initialIndex,
        canShare: canShare,
        onShare: onShare,
        onOpenVideo: onOpenVideo,
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => GalleryViewer(
        items: items,
        initialIndex: initialIndex,
        canShare: canShare,
        shareBonus: shareBonus,
        onShare: onShare,
        onOpenVideo: onOpenVideo,
      ),
    ),
  );
}

/// The full-screen viewer (R-6): "1 of 9", previous and next, swipe, close. A
/// student who has not shared is invited to ("Want to share your work too?").
class GalleryViewer extends StatefulWidget {
  const GalleryViewer({
    required this.items,
    required this.initialIndex,
    required this.canShare,
    required this.onShare,
    required this.onOpenVideo,
    this.shareBonus = 0,
    super.key,
  });

  final List<GalleryItem> items;
  final int initialIndex;
  final bool canShare;
  final VoidCallback onShare;
  final void Function(String url) onOpenVideo;

  /// The points the Worker gives for the first work of an activity. 0: not known.
  final int shareBonus;

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.items.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int to) => _controller.animateToPage(
    to,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final last = widget.items.length - 1;
    final item = widget.items[_index];
    // Figma "Gallery Viewer/mobile" (M-GA-03, M-GA-03b): a white page, padding 16,
    // gap 16. "1 of 9" and the close button on top, the work in a grey rounded
    // box, who made it, the way to share your own, and the swipe row (only when
    // there is more than one work).
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.galleryPosition(
                        _index + 1,
                        widget.items.length,
                      ),
                      style: AppText.label(color: _secondary),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('viewer-close'),
                    tooltip: context.l10n.galleryClose,
                    icon: const AppIcon(AppIcons.close),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFEEEEF1),
                      fixedSize: const Size(48, 48),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  key: const ValueKey('viewer-image-box'),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEEEF1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: widget.items.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) => _Page(
                      item: widget.items[i],
                      onOpenVideo: widget.onOpenVideo,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  Container(
                    key: const ValueKey('viewer-avatar'),
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8E8FB),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      item.initials,
                      style: AppText.body(color: _accent),
                    ),
                  ),
                  if (item.name.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Expanded(child: Text(item.name, style: AppText.label())),
                  ],
                ],
              ),
            ),
            if (widget.canShare)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 1, color: AppTheme.borderColor),
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.galleryWantToShare,
                      style: AppText.heading(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.shareBonus > 0
                          ? context.l10n.galleryWantToSharePoints(
                              widget.shareBonus,
                            )
                          : context.l10n.galleryNotHereBody,
                      style: AppText.body(color: _secondary),
                    ),
                    const SizedBox(height: 12),
                    AppPrimaryButton(
                      label: context.l10n.galleryShareWork,
                      onPressed: widget.onShare,
                      tall: true,
                    ),
                  ],
                ),
              ),
            if (widget.items.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Row(
                  children: [
                    _Arrow(
                      tooltip: context.l10n.galleryPrevious,
                      icon: AppIcons.arrowLeft,
                      onPressed: _index > 0 ? () => _go(_index - 1) : null,
                    ),
                    Expanded(
                      child: Text(
                        context.l10n.gallerySwipe,
                        textAlign: TextAlign.center,
                        style: AppText.body(color: _secondary),
                      ),
                    ),
                    _Arrow(
                      tooltip: context.l10n.galleryNext,
                      icon: AppIcons.arrowRight,
                      onPressed: _index < last ? () => _go(_index + 1) : null,
                    ),
                  ],
                ),
              )
            else
              const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;

  /// A Figma icon (`AppIcons`).
  final String icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: AppIcon(icon),
    style: IconButton.styleFrom(
      backgroundColor: const Color(0xFFEEEEF1),
      fixedSize: const Size(48, 48),
    ),
    onPressed: onPressed,
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.item, required this.onOpenVideo});

  final GalleryItem item;
  final void Function(String url) onOpenVideo;

  @override
  Widget build(BuildContext context) {
    if (item.isVideo) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.play_circle_fill_rounded,
              size: 80,
              color: AppTheme.buttonColor,
            ),
            const SizedBox(height: 14),
            AppPrimaryButton(
              label: context.l10n.galleryOpenVideo,
              onPressed: () => onOpenVideo(item.url),
            ),
          ],
        ),
      );
    }
    return InteractiveViewer(
      child: Center(
        child: Image.network(
          item.url,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(
            Icons.broken_image_outlined,
            size: 60,
            color: AppTheme.imagePlaceholder,
          ),
        ),
      ),
    );
  }
}

/// Desktop viewer (Figma "Submission overlay", 2189:13181): a 864 wide white card
/// (radius 24, padding 24 / 24 / 32, gap 20) with a 48 round arrow on each side,
/// 24 away. "1 of 9" and a 44 close on top, a 460 high picture, the student
/// (48 avatar, 22 / 32 semibold), a line, and "Want to try making this
/// yourself?" with an 80 high button (only for a student who has not shared).
class _WideViewer extends StatefulWidget {
  const _WideViewer({
    required this.items,
    required this.initialIndex,
    required this.canShare,
    required this.onShare,
    required this.onOpenVideo,
  });

  final List<GalleryItem> items;
  final int initialIndex;
  final bool canShare;
  final VoidCallback onShare;
  final void Function(String url) onOpenVideo;

  @override
  State<_WideViewer> createState() => _WideViewerState();
}

class _WideViewerState extends State<_WideViewer> {
  late int _index = widget.initialIndex.clamp(0, widget.items.length - 1);

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_index];
    final last = widget.items.length - 1;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: Center(
        child: SingleChildScrollView(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Arrow(
                tooltip: context.l10n.galleryPrevious,
                icon: AppIcons.arrowLeft,
                onPressed: _index > 0 ? () => setState(() => _index--) : null,
              ),
              const SizedBox(width: 24),
              Container(
                key: const ValueKey('viewer-card'),
                width: 864,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 48,
                      offset: Offset(0, 16),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.galleryPosition(
                              _index + 1,
                              widget.items.length,
                            ),
                            style: AppText.caption(color: _secondary),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('viewer-close'),
                          tooltip: context.l10n.galleryClose,
                          icon: const AppIcon(AppIcons.close),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xFFEEEEF1),
                            fixedSize: const Size(44, 44),
                            minimumSize: const Size(44, 44),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      key: const ValueKey('viewer-image-box'),
                      height: 460,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEEEF1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: _Page(item: item, onOpenVideo: widget.onOpenVideo),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Container(
                          key: const ValueKey('viewer-avatar'),
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0xFFE8E8FB),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            item.initials,
                            style: AppText.bodyLarge(color: _accent),
                          ),
                        ),
                        if (item.name.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.name,
                              style: AppText.heading().copyWith(
                                fontSize: 22,
                                height: 32 / 22,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (widget.canShare) ...[
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: AppTheme.borderColor),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.l10n.galleryWantToTry,
                              style: AppText.label().copyWith(
                                fontSize: 18,
                                height: 24 / 18,
                              ),
                            ),
                          ),
                          UnconstrainedBox(
                            child: AppPrimaryButton(
                              label: context.l10n.galleryShareWork,
                              onPressed: widget.onShare,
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
              const SizedBox(width: 24),
              _Arrow(
                tooltip: context.l10n.galleryNext,
                icon: AppIcons.arrowRight,
                onPressed: _index < last
                    ? () => setState(() => _index++)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
