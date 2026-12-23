import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../l10n/l10n.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/audio/clip_audio.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/hear_again_button.dart';
import '../../../../shared/widgets/speaker_button.dart';

enum ClassSectionCheckpointKind { video, submission, quiz, finalWin, generic }

class ClassSectionCheckpoint extends StatelessWidget {
  const ClassSectionCheckpoint({
    super.key,
    required this.kind,
    required this.text,
    required this.buttonLabel,
    required this.onPressed,
    this.fillAvailableHeight = false,
    this.secondaryLabel,
    this.onSecondary,
    this.hearAgain = false,
    this.audioKey,
  });

  final ClassSectionCheckpointKind kind;
  final String text;
  final String buttonLabel;
  final VoidCallback? onPressed;
  final bool fillAvailableHeight;

  /// An optional second choice under the button, for example "Not today".
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// The start page (Figma C01, M-C01): a pill under TAP Buddy that reads [text].
  final bool hearAgain;

  /// The app text key of a bundled clip: a speaker icon under the text.
  final String? audioKey;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 640;
    // The start screen (design M-C01): the orb is 256 across, the text is 16 on a
    // 24 line and the button is 343 by 56. In a thread the orb stays smaller.
    final orbSize = fillAvailableHeight
        ? math.min(256.0, MediaQuery.sizeOf(context).width - 64)
        : 160.0;

    if (fillAvailableHeight && AppBreakpoints.isWide(context)) {
      return _wideStart();
    }

    final content = Container(
      width: double.infinity,
      color: AppTheme.classroomBackground,
      padding: EdgeInsets.fromLTRB(
        16,
        fillAvailableHeight ? 24 : (compact ? 44 : 64),
        16,
        fillAvailableHeight ? 24 : 40,
      ),
      child: Center(
        // The start page (Figma M-C01): the text and the button are both 343 wide,
        // so they line up on a phone wider than 375 too.
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: fillAvailableHeight ? 343 : 740,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClassTapBuddyOrb(size: orbSize, listen: hearAgain),
              if (hearAgain) ...[
                const SizedBox(height: 16),
                HearAgainButton(speak: text),
                const SizedBox(height: 16),
              ] else
                SizedBox(height: fillAvailableHeight ? 24 : 18),
              Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                  color: AppTheme.textColor,
                ),
              ),
              if (audioKey != null) SpeakerButton(audioKey: audioKey!),
              SizedBox(height: fillAvailableHeight ? 16 : 18),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 343),
                child: AppPrimaryButton(
                  label: buttonLabel,
                  onPressed: onPressed,
                  tall: true,
                ),
              ),
              if (secondaryLabel != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onSecondary,
                  child: Text(
                    secondaryLabel!,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.buttonColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (!fillAvailableHeight) return content;

    // The start screen sits in the middle of the free space (design M-C01).
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(child: content),
        ),
      ),
    );
  }
}

/// Desktop start page (Figma C01, 2189:11667): white, from the top with 24 above.
/// Orb 320, 44 to the text (28 / 36, 800 wide), 20 to a 360 x 80 button.
extension on ClassSectionCheckpoint {
  Widget _wideStart() => Container(
    color: Colors.white,
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(32, 24, 32, 16),
    child: SingleChildScrollView(
      child: Column(
        children: [
          ClassTapBuddyOrb(size: 320, listen: hearAgain),
          if (hearAgain) ...[
            const SizedBox(height: 16),
            HearAgainButton(speak: text, wide: true),
            const SizedBox(height: 16),
          ] else
            const SizedBox(height: 44),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 28,
                height: 36 / 28,
                letterSpacing: -0.14,
                color: AppTheme.textColor,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 360,
            child: AppPrimaryButton(
              label: buttonLabel,
              onPressed: onPressed,
              desktop: true,
              labelStyle: GoogleFonts.inter(
                fontSize: 18,
                height: 24 / 18,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
          if (secondaryLabel != null)
            TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
        ],
      ),
    ),
  );
}

/// TAP Buddy's circle (design M-C01): soft purple blobs around a dark circle
/// with the TAP Buddy avatar and its name. With [listen] (the start page) it says
/// "Speaking" and the blobs pulse while a voice plays. Without it, it is still:
/// a pulse that is not tied to a sound would look like speaking (R-17).
class ClassTapBuddyOrb extends ConsumerStatefulWidget {
  const ClassTapBuddyOrb({super.key, this.size = 136, this.listen = false});

  final double size;
  final bool listen;

  @override
  ConsumerState<ClassTapBuddyOrb> createState() => _ClassTapBuddyOrbState();
}

class _ClassTapBuddyOrbState extends ConsumerState<ClassTapBuddyOrb>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final speaking = widget.listen && ref.watch(clipPlayerProvider) != null;
    if (speaking && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!speaking && (_pulse.isAnimating || _pulse.value != 0)) {
      _pulse.stop();
      _pulse.value = 0;
    }
    // Figma M-C01: a 256 orb has a 144 dark circle and a 35 avatar in it.
    final dark = size * 0.5625;
    final avatar = dark * 0.244;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Three soft blobs, turned a little against each other.
          for (final (angle, alpha) in [(0.0, 0.34), (0.8, 0.3), (1.6, 0.26)])
            ScaleTransition(
              scale: Tween(begin: 1.0, end: 1.07).animate(_pulse),
              child: Transform.rotate(
                angle: angle,
                child: Container(
                  width: size,
                  height: size * 0.9,
                  decoration: BoxDecoration(
                    color: const Color(0xFF9A8BFF).withValues(alpha: alpha),
                    borderRadius: BorderRadius.all(
                      Radius.elliptical(size / 2, size * 0.45),
                    ),
                  ),
                ),
              ),
            ),
          Container(
            width: dark,
            height: dark,
            decoration: const BoxDecoration(
              color: Color(0xFF333333),
              shape: BoxShape.circle,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: avatar,
                  height: avatar,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD7F5D9),
                    shape: BoxShape.circle,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/onboarding/TAP-bot.png',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(Icons.smart_toy_rounded, size: avatar * 0.6),
                  ),
                ),
                SizedBox(height: size * 0.03),
                Text(
                  context.l10n.classTapBuddy,
                  style: GoogleFonts.inter(
                    fontSize: math.max(9, size * 0.045),
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                if (speaking)
                  Text(
                    context.l10n.classSpeaking,
                    style: GoogleFonts.inter(
                      fontSize: math.max(8, size * 0.04),
                      color: const Color(0xFFB5B5BD),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
