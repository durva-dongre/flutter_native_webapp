import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/gallery/gallery_models.dart';
import '../../../../domain/gallery/gallery_provider.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/media/open_in_new_tab.dart';
import '../../../../shared/widgets/gallery_viewer.dart';

/// "See what friends made 👀" and three tiles (design M-S-01 and M-S-04). The
/// emoji are part of the design. When there is real work (product team, 8 Dec),
/// a tile shows it: a photo, or a grey box for a video (no poster yet). A tile
/// with no work keeps its emoji. A tap opens the work of other students (R-85):
/// the label opens the first, a tile opens its own.
class FriendsMadeRow extends StatelessWidget {
  const FriendsMadeRow({
    super.key,
    required this.onOpen,
    this.items = const [],
    this.wide = false,
  });

  /// Desktop (Figma S-01): tiles 120×96, radius 12, 2 px border, 36 emoji, gap 12.
  final bool wide;

  /// The work of other students, in order. Only the first three are shown.
  final List<GalleryItem> items;

  /// The place of the work to open, 0 for the label.
  final ValueChanged<int> onOpen;

  static const _emoji = ['🐱', '🚀', '🌈'];

  Widget _emojiTile(int i) =>
      Text(_emoji[i], style: TextStyle(fontSize: wide ? 36 : 24));

  Widget _content(int i) {
    if (i >= items.length) return _emojiTile(i);
    final item = items[i];
    if (item.isVideo) {
      return ColoredBox(
        key: ValueKey('friend-video-$i'),
        color: const Color(0xFFEEEEF1),
        child: const Center(
          child: Icon(
            Icons.play_circle_fill_rounded,
            size: 32,
            color: AppTheme.buttonColor,
          ),
        ),
      );
    }
    return Image.network(
      item.url,
      key: ValueKey('friend-photo-$i'),
      width: double.infinity,
      height: double.infinity,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Center(child: _emojiTile(i)),
    );
  }

  Widget _tileSlot(Widget tile) =>
      wide ? SizedBox(width: 120, child: tile) : Expanded(child: tile);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => onOpen(0),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              context.l10n.classSeeFriends,
              style: AppText.caption(color: AppTheme.subheadingColor),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < _emoji.length; i++) ...[
              if (i > 0) SizedBox(width: wide ? 12 : 8),
              _tileSlot(
                InkWell(
                  key: ValueKey('friend-tile-$i'),
                  onTap: () => onOpen(i),
                  borderRadius: BorderRadius.circular(wide ? 12 : 10),
                  child: Container(
                    height: wide ? 96 : 72,
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(wide ? 12 : 10),
                      border: Border.all(
                        color: AppTheme.borderColor,
                        width: wide ? 2 : 1,
                      ),
                    ),
                    child: _content(i),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// [FriendsMadeRow] with the real work of other students. A tap opens the same
/// overlay page as the Gallery (product team, 7 Dec), over the activity. With no
/// work to show yet, it opens the Gallery page.
class ClassFriendsMade extends ConsumerWidget {
  const ClassFriendsMade({super.key, this.wide = false});

  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(galleryProvider).items;
    return FriendsMadeRow(
      wide: wide,
      items: items,
      onOpen: (i) {
        if (items.isEmpty) {
          context.go(AppRoutes.gallery);
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => GalleryViewer(
              items: items,
              initialIndex: i,
              // The student is on the page where the work is sent.
              canShare: false,
              onShare: () {},
              onOpenVideo: openInNewTab,
            ),
          ),
        );
      },
    );
  }
}
