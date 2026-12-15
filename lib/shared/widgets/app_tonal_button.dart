import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_text.dart';

/// The secondary button of the Figma ("Secondary Button/mobile-48"): light purple
/// with a dark purple label, for a second choice such as "I'll do it later →"
/// (design S-01). 48 high, radius 12, Label Large (16 / 24, medium). An optional
/// arrow or icon after the label.
class AppTonalButton extends StatelessWidget {
  const AppTonalButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.trailing,
    this.height = 48,
    this.minWidth = 0,
    this.radius = 12,
    this.desktop = false,
    this.background = const Color(0xFFE8E8FB),
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? trailing;

  /// 48 high by default. The "Ask TAP" button of the header is 48 by 96 (Figma).
  final double height;
  final double minWidth;

  /// 12 by default (Figma radius-md).
  final double radius;

  /// Figma "Secondary Button/desktop-48": 24 side padding, label 18 / 24 medium.
  final bool desktop;

  /// Light purple by default. Figma C20 draws the "Quiz" button in #D2D2F7.
  final Color background;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: const Color(0xFF3E3EA8),
        minimumSize: Size(minWidth, height),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(horizontal: desktop ? 24 : 16),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: desktop
                  ? GoogleFonts.inter(
                      fontSize: 18,
                      height: 24 / 18,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF3E3EA8),
                    )
                  : AppText.labelLarge(color: const Color(0xFF3E3EA8)),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            Icon(trailing, size: 18),
          ],
        ],
      ),
    );
  }
}
