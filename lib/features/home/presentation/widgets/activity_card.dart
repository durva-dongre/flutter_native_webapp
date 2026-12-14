import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import 'card_deck_wrapper.dart';

/// The one Home card of the design (Figma M-F2-01, "Activity card"): a thumbnail,
/// the title, a chip, and a primary button. Every Home state uses it, so the
/// start, the quiz, the send-project and the waiting cards look the same (QA:
/// "buttons and UI colours are inconsistent and do not match the design").
class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.title,
    this.buttonLabel,
    this.onPressed,
    this.thumbnailUrl,
    this.status,
    this.chip,
    this.body,
  });

  final String title;

  /// Without a label there is no button (the card is only information).
  final String? buttonLabel;
  final VoidCallback? onPressed;

  /// Where the activity stands (an [ActivityStatusPill]), above the title.
  final Widget? status;

  /// The activity's picture: the video's picture from YouTube (product bug #35).
  /// Without one, or if it does not load, a grey tile.
  final String? thumbnailUrl;

  /// The points of the activity (an [ActivityChip]), under the title.
  final Widget? chip;

  /// A line of explanation under the chip (for example while waiting).
  final String? body;

  @override
  Widget build(BuildContext context) {
    // Figma "Activity card": padding 16 and gap 16. The card is as high as its
    // content, with no empty space above the button.
    // Desktop (Figma F2-01 "Card v2- Home"): a 240 picture, the title in Desktop
    // Title (28 / 36), and an 80 high button with a 18 / 24 medium label.
    final wide = AppBreakpoints.isWide(context);
    return CardDeckWrapper(
      wide: wide,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              key: const ValueKey('activity-thumb'),
              height: wide ? 240 : 176,
              decoration: BoxDecoration(
                color: const Color(0xFFEEEEF1),
                borderRadius: BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: thumbnailUrl == null || thumbnailUrl!.isEmpty
                  ? const _Placeholder()
                  : Image.network(
                      thumbnailUrl!,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const _Placeholder(),
                    ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (status != null) ...[status!, const SizedBox(height: 12)],
                  Text(
                    title,
                    style: wide
                        ? GoogleFonts.inter(
                            fontSize: 28,
                            height: 36 / 28,
                            letterSpacing: -0.14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textColor,
                          )
                        : AppText.title(),
                  ),
                  if (chip != null) ...[const SizedBox(height: 12), chip!],
                  if (body != null) ...[
                    const SizedBox(height: 12),
                    Text(body!, style: AppText.bodyLarge()),
                  ],
                ],
              ),
            ),
            if (buttonLabel != null) ...[
              const SizedBox(height: 16),
              AppPrimaryButton(
                label: buttonLabel!,
                onPressed: onPressed,
                tall: true,
                desktop: wide,
                labelStyle: wide
                    ? GoogleFonts.inter(
                        fontSize: 18,
                        height: 24 / 18,
                        fontWeight: FontWeight.w500,
                      )
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(Icons.image_outlined, color: Color(0xFFB9BBC8), size: 30),
  );
}

/// The chip of the design (Figma "Chips/gamification-points"): a light orange
/// pill with an orange icon and dark orange text.
class ActivityChip extends StatelessWidget {
  const ActivityChip({super.key, required this.text, this.icon, this.leading});

  /// An icon, or a [leading] widget (for example the points coin) instead.
  final IconData? icon;
  final Widget? leading;
  final String text;

  @override
  Widget build(BuildContext context) {
    // Desktop (Figma "Chips/gamification-points"): 20 coin, 14 / 20 medium text,
    // 8 at the left, 12 at the right, 6 above and below.
    final wide = AppBreakpoints.isWide(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('activity-chip'),
        padding: wide
            ? const EdgeInsets.fromLTRB(8, 6, 12, 6)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFCEFD6),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (wide && leading != null)
              SizedBox(width: 20, height: 20, child: FittedBox(child: leading))
            else
              leading ?? Icon(icon, size: 16, color: const Color(0xFFE8A13B)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: GoogleFonts.inter(
                  fontSize: wide ? 14 : 13,
                  height: wide ? 20 / 14 : null,
                  fontWeight: wide ? FontWeight.w500 : FontWeight.w600,
                  color: const Color(0xFF9A5B00),
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the activity stands, above the title (Figma "Card v2", product team
/// 8 Dec): a white pill with a thin line, a small icon and grey text.
class ActivityStatusPill extends StatelessWidget {
  const ActivityStatusPill({super.key, required this.text, required this.icon});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('activity-status'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFDEDEE3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: const Color(0xFFE8A13B)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF6B6B76),
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
