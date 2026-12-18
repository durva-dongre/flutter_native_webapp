
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import 'app_icon.dart';

/// A simple selectable tile: a label (and an optional short sublabel),
/// centred, in a rounded box that fills soft purple and gets a thicker
/// accent border when picked. No separate "Select" / "Selected" chip --
/// for choices young students make often (yes/no, gender, a class), the
/// fill and border already say what is picked, with one less word to read.
/// A short, fixed height, so several in a row or a grid stay compact.
///
/// The label is always centred both ways and clipped to one line with an
/// ellipsis if it would not otherwise fit -- so a longer label (e.g.
/// "Class 10B" next to "Class 1A") never grows the tile or pushes it out of
/// line with the rest of a [GridView] row; every tile in a grid stays the
/// same size and lines up, however long its own text happens to be.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    required this.label,
    required this.selected,
    required this.onSelect,
    this.sublabel,
    this.wide = false,
    super.key,
  });

  final String label;
  final String? sublabel;
  final bool selected;
  final VoidCallback? onSelect;

  /// Desktop sizing: bigger text and a taller tile.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final borderWidth = selected ? 2.0 : 1.0;
    final labelColor = selected ? AppTheme.buttonColor : AppTheme.textColor;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: Container(
        height: wide ? 64 : 56,
        padding: EdgeInsets.symmetric(
          horizontal: (wide ? 16 : 12) - borderWidth,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTheme.softLavender : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.buttonColor : AppTheme.borderColor,
            width: borderWidth,
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: wide ? 18 : 16,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                  if (sublabel != null && sublabel!.isNotEmpty)
                    Text(
                      sublabel!,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: wide ? 13 : 11,
                        color: selected
                            ? AppTheme.buttonColor
                            : AppTheme.subheadingColor,
                      ),
                    ),
                ],
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 8),
              AppIcon(AppIcons.check, size: wide ? 20 : 16, color: AppTheme.buttonColor),
            ],
          ],
        ),
      ),
    );
  }
}