import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../providers/reveal_asset_resolver.dart';
import 'picture_quarters.dart';

/// "Today's puzzle" beside the chat on desktop (Figma "Picture Reveal Panel/
/// desktop", 1984:29680): a 240 wide card with the 208 puzzle, four progress
/// bars and one line that says how far the student is. Replaces the floating
/// badge of the phone.
class PicturePanelDesktop extends StatelessWidget {
  const PicturePanelDesktop({
    required this.unitIndex,
    required this.pieces,
    super.key,
  });

  final int unitIndex;
  final int pieces;

  // The line follows the pieces (copy sheet TXT-0298, 0299, 0309, 0311: the ones in
  // Figma). TXT-0305, 0306, 0308 and 0310 are old prototype text, not used.
  String _caption(BuildContext context) {
    final l = context.l10n;
    return switch (pieces) {
      <= 0 => l.classPanelPieces0,
      1 => l.classPanelPieces1,
      2 => l.classPanelPieces2,
      3 => l.classPanelPieces3,
      _ => l.classPictureFullBody,
    };
  }

  @override
  Widget build(BuildContext context) {
    final n = pieces.clamp(0, 4);
    return Container(
      key: const ValueKey('picture-panel'),
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.classTodaysPicture,
            style: GoogleFonts.inter(
              fontSize: 18,
              height: 24 / 18,
              fontWeight: FontWeight.w500,
              color: AppTheme.textColor,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 208,
            height: 208,
            child: FutureBuilder<String>(
              future: RevealAssetResolver.resolve(unitIndex),
              builder: (context, snapshot) => PictureQuarters(
                asset: snapshot.data,
                pieces: n,
                radius: 16,
                desktop: true,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    key: ValueKey('panel-bar-$i-${i < n ? 'on' : 'off'}'),
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < n
                          ? AppTheme.buttonColor
                          : AppTheme.borderColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _caption(context),
            style: GoogleFonts.inter(
              fontSize: 14,
              height: 20 / 14,
              color: AppTheme.subheadingColor,
            ),
          ),
        ],
      ),
    );
  }
}
