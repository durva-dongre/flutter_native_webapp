import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/audio/clip_audio.dart';
import '../../../shared/widgets/tap_buddy_disc.dart';

/// SL-20b: "Let's take a short break" -- shown instead of the class-code
/// screen after too many wrong-code tries.
///
/// Matches the Figma mock exactly: logo header, disc, bold heading, one
/// short grey subtitle line ("Too many tries on this computer."), a small
/// "Hear again" pill, a two-line countdown card ("Try again in" over a big
/// bold clock), a small grey "Not sure of the code? Ask your teacher." line
/// underneath the card, then a full-width flat grey button that itself
/// reads the live countdown ("Try again in 4:59") and only turns into a
/// real, tappable accent button once the countdown reaches zero.
///
/// The logo header (crest top-left, TAP wordmark top-right) is copied
/// pixel-for-pixel from [AuthFrame] the same way [SchoolLanguageScreen]'s
/// is, rather than routed through [SchoolStepLayout] (which wraps
/// [AuthFrame] but also adds its own disc/heading scaffolding this screen
/// doesn't want verbatim -- the countdown card and the two-line button
/// below it have no equivalent in [SchoolStepLayout]'s children list).
///
/// [onExpired] is called once, right when the timer reaches zero, so the
/// caller can re-enable its own form instead of this screen trying to pop
/// itself.
///
/// BUG FIX (ticket 13: "Hear Again functionality is not working on the
/// Incorrect Code Attempt screen"): `_hearAgain` used to be an empty stub
/// (same pattern as the Welcome screen's ticket-5 bug). Now wired to the
/// same `clipPlayerProvider` / `speechUrlProvider` pipeline, reading the
/// rate-limited explanation line in the active language.
class SchoolRateLimitedScreen extends ConsumerStatefulWidget {
  const SchoolRateLimitedScreen({
    required this.lockedFor,
    required this.onExpired,
    this.onRetry,
    super.key,
  });

  /// How long the device is locked for, counted down from the moment this
  /// screen appears. The mock shows 4:59 as the starting point for a
  /// 5-minute lock.
  final Duration lockedFor;

  /// Called exactly once, when the countdown reaches zero.
  final VoidCallback onExpired;

  /// Pressing the button once the countdown has reached zero. If null, the
  /// button still enables at 0:00 but does nothing further -- the caller is
  /// expected to have already navigated away via [onExpired].
  final VoidCallback? onRetry;

  @override
  ConsumerState<SchoolRateLimitedScreen> createState() =>
      _SchoolRateLimitedScreenState();
}

class _SchoolRateLimitedScreenState
    extends ConsumerState<SchoolRateLimitedScreen> {
  late Duration _remaining = widget.lockedFor;
  Timer? _ticker;
  bool _expiredFired = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final next = _remaining - const Duration(seconds: 1);
    setState(() => _remaining = next.isNegative ? Duration.zero : next);
    if (_remaining == Duration.zero) {
      _ticker?.cancel();
      if (!_expiredFired) {
        _expiredFired = true;
        widget.onExpired();
      }
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// BUG FIX (ticket 13): was a no-op stub. Reads the two explanatory lines
  /// shown on this screen in the active language and plays them through the
  /// same voice pipeline used across the rest of the school flow.
  void _hearAgain() {
    final lang = Localizations.localeOf(context).languageCode;
    final voice = const {'hi': 'hi-IN', 'en': 'en-IN'}[lang] ?? 'en-IN';
    final l = context.l10n;
    final text = '${l.schoolRateLimitedTitle}. ${l.schoolRateLimitedBody}';
    if (text.trim().isEmpty) return;
    final path = 'voice:$voice|$text';
    ref
        .read(clipPlayerProvider.notifier)
        .toggle(path, url: () => ref.read(speechUrlProvider)(text, voice));
  }

  String get _clock {
    final totalSeconds = _remaining.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = AppBreakpoints.isWide(context);
    final expired = _remaining == Duration.zero;
    final playing = ref.watch(clipPlayerProvider)?.startsWith('voice:') ?? false;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              // Same outer bounds as AuthFrame.
              constraints: BoxConstraints(maxWidth: wide ? 1248 : 480),
              child: Padding(
                // Same padding as AuthFrame, same two breakpoints.
                padding: wide
                    ? const EdgeInsets.symmetric(horizontal: 24, vertical: 32)
                    : const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  children: [
                    // AuthFrame's logo row, verbatim.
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
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 560 : 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          TapBuddyDisc(size: wide ? 220 : 160),
                          SizedBox(height: wide ? 24 : 16),
                          Text(
                            l.schoolRateLimitedTitle,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: wide ? 24 : 20,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Figma: one short line only -- "Too many tries on
                          // this computer." The "ask your teacher" line is
                          // its own separate, smaller line under the
                          // countdown card (see schoolRateLimitedBody2
                          // below), not part of this sentence.
                          Text(
                            l.schoolRateLimitedBody,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppTheme.subheadingColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.center,
                            child: IntrinsicWidth(
                              child: _HearAgainPill(
                                onTap: _hearAgain,
                                playing: playing,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _CountdownCard(
                            label: l.schoolTryAgainInLabel,
                            clock: _clock,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l.schoolRateLimitedBody2,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppTheme.subheadingColor,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: _RateLimitButton(
                              label: expired
                                  ? l.schoolRateLimitedReady
                                  : l.schoolTryAgainIn(_clock),
                              enabled: expired,
                              onPressed: expired
                                  ? (widget.onRetry ?? widget.onExpired)
                                  : null,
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

/// The small "Try again in" / "4:59" card -- a soft lavender rounded box,
/// a tiny grey label on top and a big bold accent-colored clock under it.
class _CountdownCard extends StatelessWidget {
  const _CountdownCard({required this.label, required this.clock});

  final String label;
  final String clock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.softLavender,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppTheme.subheadingColor,
            ),
          ),
          Text(
            clock,
            style: GoogleFonts.inter(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppTheme.buttonColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// The big button at the bottom: a flat, disabled-looking grey box reading
/// the live countdown while locked ("Try again in 4:59"), and only becomes
/// a real tappable accent-colored button once [enabled] is true.
class _RateLimitButton extends StatelessWidget {
  const _RateLimitButton({
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? AppTheme.buttonColor : const Color(0xFFE4E4E9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: enabled ? Colors.white : AppTheme.subheadingColor,
          ),
        ),
      ),
    );
  }
}

/// "🔊 Hear again" -- identical widget to the one on SL-10
/// ([SchoolLanguageScreen]), duplicated here (not imported, since that one
/// is private to its file) rather than shared, to keep each screen's file
/// self-contained. No fixed height -- see that screen's own doc comment for
/// why a hardcoded height fights the box IntrinsicWidth computes.
///
/// BUG FIX (ticket 13): now takes [playing] and shows a stop icon while
/// audio plays, matching the fix applied to the Welcome screen's identical
/// pill, so there is visible feedback that the (now-working) tap did
/// something.
class _HearAgainPill extends StatelessWidget {
  const _HearAgainPill({required this.onTap, this.playing = false});

  final VoidCallback onTap;
  final bool playing;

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
            Icon(
              playing ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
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