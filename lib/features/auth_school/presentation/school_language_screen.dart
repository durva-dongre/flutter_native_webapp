import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/tap_buddy_disc.dart';

/// SL-10: "Namaste! I'm TAP Buddy". `/school/welcome`.
///
/// The logo row -- sizes, breakpoint widths/heights, and padding -- is
/// copied exactly from [AuthFrame] (the frame every other auth/school
/// screen uses): a `spaceBetween` `Row` with explicit `width`+`height` per
/// breakpoint, inside the same `ConstrainedBox` (1248/480) and `Padding`
/// (24/32 desktop, 16/12/16/24 mobile) that screen uses. [AuthFrame] itself
/// isn't reused here because its `child` sits directly below the logos with
/// no room of its own to centre a narrower column (this screen's
/// disc/pills/button block wants a tighter 560/420 max width, not the full
/// 1248/480 [AuthFrame] gives its content) -- but the header above that
/// point is pixel-for-pixel the same markup.
///
/// The "Hear again" pill is wrapped in [Align] + [IntrinsicWidth] so it
/// hugs its own content width instead of stretching to the Start button's
/// width below it; [_HearAgainPill] itself has no fixed height (sizing
/// purely from padding), since a fixed height fought the exact box
/// [IntrinsicWidth] computes and clipped the row inside by a few pixels.
class SchoolLanguageScreen extends ConsumerStatefulWidget {
  const SchoolLanguageScreen({super.key});

  @override
  ConsumerState<SchoolLanguageScreen> createState() =>
      _SchoolLanguageScreenState();
}

class _SchoolLanguageScreenState extends ConsumerState<SchoolLanguageScreen> {
  /// Figma shows English selected by default. Only the first two supported
  /// languages are offered here (English, Hindi).
  late String _languageCode = AppConstants.defaultLanguageCode;

  List<AppLanguage> get _choices =>
      AppConstants.supportedLanguages.take(2).toList(growable: false);

  void _hearAgain() {
    // shortcut: no audio pipeline wired up yet for this screen -- the button
    // is kept so the layout matches Figma exactly and can be wired to
    // read-aloud once that lands (see SettingsSheet._readAloud).
  }

  void _start() {
    // Deliberately does NOT reset schoolLoginFlowProvider: by the time this
    // screen shows, the flow already has a resolved SchoolInfo in it,
    // either from a code just typed in (SchoolEntryScreen._continue) or a
    // session restored from this device's earlier sign-in
    // (SchoolEntryScreen._init). Resetting here would throw that away and
    // force the school to be resolved again right after this screen.
    context.push(
      Uri(
        path: AppRoutes.schoolClassSelect,
        queryParameters: {'lang': _languageCode},
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = AppBreakpoints.isWide(context);
    // The real resolved school name (e.g. "ZP School, Wagholi") -- not the
    // raw school_id/code from the address bar. By the time this screen
    // shows, schoolLoginFlowProvider already has a resolved SchoolInfo in
    // it, either from a code just typed in or a session restored on this
    // device (see SchoolEntryScreen).
    final schoolName = ref.watch(schoolLoginFlowProvider).schoolInfo?.schoolName;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              // Same outer bounds as AuthFrame: 1248 desktop (1200 + 24
              // side padding), 480 mobile.
              constraints: BoxConstraints(maxWidth: wide ? 1248 : 480),
              child: Padding(
                // Same padding as AuthFrame, same two breakpoints.
                padding: wide
                    ? const EdgeInsets.symmetric(horizontal: 24, vertical: 32)
                    : const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  children: [
                    // AuthFrame's logo row, verbatim: spaceBetween, same
                    // explicit width/height pairs per breakpoint.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Image.asset(
                          'assets/logos/gov-logo.png',
                          width: wide ? 97 : 56,
                          height: wide ? 99 : 57.261,
                        ),
                        Image.asset(
                          'assets/logos/tap_logo.png',
                          width: wide ? 275 : 150,
                          height: wide ? 65 : 35.543,
                        ),
                      ],
                    ),
                    SizedBox(height: wide ? 32 : 16),
                    // This screen's own content, narrower than the full
                    // AuthFrame width -- centred under the logo row.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 560 : 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          TapBuddyDisc(size: wide ? 220 : 160),
                          SizedBox(height: wide ? 24 : 16),
                          Text(
                            l.schoolLanguageTitle,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: wide ? 24 : 20,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.schoolLanguagePrompt,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppTheme.subheadingColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Single-line row, tight pills -- matches the
                          // screenshot's "English  हिंदी" side-by-side
                          // spacing.
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final (i, lang) in _choices.indexed) ...[
                                if (i > 0) const SizedBox(width: 8),
                                _LanguagePill(
                                  label: lang.nativeLabel,
                                  selected: _languageCode == lang.code,
                                  onTap: () => setState(
                                    () => _languageCode = lang.code,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Align + IntrinsicWidth: the only combination
                          // that cannot stretch regardless of what
                          // constraints the Column above hands down --
                          // IntrinsicWidth reports its child's natural
                          // width upward as a hard requirement, Align then
                          // sizes exactly to that.
                          Align(
                            alignment: Alignment.center,
                            child: IntrinsicWidth(
                              child: _HearAgainPill(onTap: _hearAgain),
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: _StartButton(
                              label: l.schoolStart,
                              onPressed: _start,
                            ),
                          ),
                          if (schoolName != null &&
                              schoolName.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              schoolName,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: AppTheme.subheadingColor,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: () {},
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: const Size(44, 32),
                              tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              l.schoolTeacherSignIn,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                                color: AppTheme.buttonColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One language pill: small, tight to its text, a thin border normally and
/// a solid accent fill + white text when selected -- matching the
/// screenshot's filled "English" pill next to the plain-bordered "हिंदी".
class _LanguagePill extends StatelessWidget {
  const _LanguagePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        // Devanagari glyphs (matras above/below the baseline, conjuncts)
        // need more vertical room than Latin text at the same font size --
        // a tight fixed height clipped the हिन्दी label (visible as a
        // RenderFlex overflow warning through the pill). A little extra
        // height plus vertical padding and an explicit line-height on the
        // text gives Devanagari the headroom it needs while Latin text
        // just sits centred in the extra space.
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTheme.buttonColor : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppTheme.buttonColor : AppTheme.borderColor,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            height: 1.6,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textColor,
          ),
        ),
      ),
    );
  }
}

/// "🔊 Hear again": a quiet lavender ghost pill under the language pills.
/// Small and tight to its own text/icon -- callers must size it via
/// [Align] + [IntrinsicWidth] (see [SchoolLanguageScreen]), not rely on
/// this widget to refuse a stretched width on its own.
///
/// No fixed height: [IntrinsicWidth] on the parent computes an exact tight
/// box for this widget and hands it straight back down, so a hardcoded
/// height here can end up shaved by a pixel or two against that computed
/// constraint and clip the `Row` inside (seen as a RenderFlex overflow).
/// Sizing purely from padding avoids any such mismatch -- the box is always
/// exactly as tall as its content needs.
class _HearAgainPill extends StatelessWidget {
  const _HearAgainPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.softLavender,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.buttonColor.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.volume_up_rounded,
              size: 11,
              color: AppTheme.buttonColor,
            ),
            const SizedBox(width: 3),
            Text(
              context.l10n.schoolHearAgain,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                height: 1,
                color: AppTheme.buttonColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The big solid "Start" button -- full width, matching the screenshot's
/// tall, bold, rounded accent button.
class _StartButton extends StatelessWidget {
  const _StartButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.buttonColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}