import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import 'school_widgets.dart';

/// The app bar shared by SL-40 (Find your name) and SL-60 (Is this you?):
/// a 44 grey round back button top-left, the class + school as plain
/// text ("Class 7B · ZP School, Wagholi") sitting slightly left of centre
/// rather than dead-centre (so it reads as a title following the back
/// button, not as a floating centred label fighting the logos for the
/// middle of the bar), and the two co-brand logo tiles, top-right -- a
/// different, simpler bar than [SchoolStepLayout]'s own header (that one
/// centres a big [TapBuddyDisc] and has no back button or logos of its own,
/// matching SL-10/SL-20/SL-30 instead). Built fresh rather than folded into
/// [SchoolStepLayout], since the two layouts share no structure: one is
/// "disc, heading, prompt", the other is "bar, heading, prompt" with the
/// where-you-are string living in the bar instead of the heading.
///
/// [classLabel] is the "Class 7B" part (see `classShortLabel`); [schoolName]
/// the "ZP School, Wagholi" part. Either may be empty, in which case the
/// joining " · " is dropped too rather than shown dangling.
class SchoolClassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SchoolClassAppBar({
    required this.classLabel,
    required this.schoolName,
    this.onBack,
    super.key,
  });

  final String classLabel;
  final String schoolName;

  /// Defaults to `Navigator.maybePop` the same way [AppHeader]'s own back
  /// button does, so a screen that does not care can just omit this.
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final title = [
      if (classLabel.isNotEmpty) classLabel,
      if (schoolName.isNotEmpty) schoolName,
    ].join(' · ');

    return Container(
      height: preferredSize.height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        children: [
          InkResponse(
            key: const ValueKey('school-bar-back'),
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
            radius: 22,
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFFEEEEF1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 20,
                color: AppTheme.textColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Left-weighted rather than centred in the full bar: the title
          // sits in the space between the back button and the logos and is
          // left-aligned within it, so it reads immediately after the back
          // button instead of floating in the bar's dead centre (where it
          // would drift off-centre anyway once the logos' width is taken
          // into account). A plain Expanded + centred Text used to put it
          // in the middle of the WHOLE bar, which visually read as
          // off-balance toward the logos; this reads as balanced toward
          // the back button instead, matching the mock.
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                textAlign: TextAlign.left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const _CoBrandTiles(),
        ],
      ),
    );
  }
}

/// The two logo tiles, top-right -- the same two assets
/// [PostOnboardingBrand] uses, sized for this bar's 64 height. Slightly
/// bigger than the bar's earlier 32-high tiles so the crest and wordmark
/// read clearly rather than looking shrunk to fit; the bar itself stays 64
/// tall, so the tiles now take up more of its height instead of sitting in
/// a lot of empty padding. Kept separate from [PostOnboardingBrand] rather
/// than reusing it directly: that widget is also wrapped in
/// [BuildInfoToggle] and sits centred as its own row, while this one is
/// deliberately right-aligned inside a bar that already has other things in
/// it.
///
/// Each [Image.asset] is given an explicit `width` matching its tile (and
/// deliberately no `height`, so it scales from its own aspect ratio inside
/// the tile's fixed height) -- a bare `Image.asset(asset, fit: ...)` with no
/// size of its own reports `width == null` to anything inspecting the
/// widget, even though the surrounding `Container` happens to constrain it
/// visually; callers (and tests) that read the crest's intended width off
/// the `Image` itself need that value to actually be set on the widget.
class _CoBrandTiles extends StatelessWidget {
  const _CoBrandTiles();

  @override
  Widget build(BuildContext context) {
    Widget tile(String asset, double w) => Container(
      height: 40,
      width: w,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEEEF1),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Image.asset(asset, width: w, fit: BoxFit.contain),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        tile('assets/logos/gov-logo.png', 42),
        const SizedBox(width: 5),
        tile('assets/logos/tap-otherLogo.png', 48),
      ],
    );
  }
}

/// The layout shared by SL-40 and SL-60: [SchoolClassAppBar] on top, then a
/// plain white body with the heading, prompt, an optional "Hear again"
/// pill, an optional error banner, then the step's own content -- all
/// centred in a column, same max width as [SchoolStepLayout] on desktop.
/// Unlike [SchoolStepLayout], there is no [TapBuddyDisc] here: Figma draws
/// neither SL-40 nor SL-60 with the mascot, the app bar's where-you-are
/// text stands in for it.
class SchoolClassStepLayout extends StatelessWidget {
  const SchoolClassStepLayout({
    required this.classLabel,
    required this.schoolName,
    required this.title,
    required this.prompt,
    required this.children,
    this.onBack,
    this.showHearAgain = true,
    this.onHearAgain,
    this.errorText,
    super.key,
  });

  final String classLabel;
  final String schoolName;
  final String title;
  final String prompt;
  final List<Widget> children;
  final VoidCallback? onBack;
  final bool showHearAgain;
  final VoidCallback? onHearAgain;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: SchoolClassAppBar(
        classLabel: classLabel,
        schoolName: schoolName,
        onBack: onBack,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    prompt,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppTheme.subheadingColor,
                    ),
                  ),
                  if (showHearAgain) ...[
                    const SizedBox(height: 12),
                    // Align + IntrinsicWidth, not a plain Center: the
                    // Column above stretches its children
                    // (crossAxisAlignment: stretch), so a bare Center still
                    // hands the pill the full stretched width and it
                    // renders full-bleed instead of hugging its own text --
                    // IntrinsicWidth reports the pill's natural width
                    // upward as a hard requirement and Align then sizes
                    // exactly to that, the same fix already used for this
                    // pill on SL-10/SL-20b.
                    Align(
                      child: IntrinsicWidth(
                        child: _HearAgainPill(onTap: onHearAgain ?? () {}),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (errorText != null) ...[
                    SchoolErrorBanner(text: errorText!),
                    const SizedBox(height: 16),
                  ],
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Same "🔊 Hear again" pill as [SchoolLanguageScreen]'s own private one,
/// duplicated here (not imported) since that one is private to its file and
/// this layout is used by different screens -- kept visually identical.
class _HearAgainPill extends StatelessWidget {
  const _HearAgainPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.softLavender,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.volume_up_rounded,
              size: 16,
              color: AppTheme.buttonColor,
            ),
            const SizedBox(width: 6),
            Text(
              context.l10n.schoolHearAgain,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.buttonColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}