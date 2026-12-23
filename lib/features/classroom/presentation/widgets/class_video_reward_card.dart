import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/text/emoji_text.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/speaker_button.dart';

/// The screen after the video (design M-C05): the points picture, TAP Buddy's
/// message and Continue. QA bug 6: the picture was a full-width square, the text
/// 18 and the button 76 high, so it covered almost the whole screen.
class ClassVideoRewardCard extends StatelessWidget {
  const ClassVideoRewardCard({
    super.key,
    required this.text,
    this.image,
    this.buttonLabel,
    this.onContinue,
  });

  /// No picture when the video was watched before: only the text bubble.
  final String? image;
  final String text;

  /// No button: the chat goes on by itself (product feedback 2026-12).
  final String? buttonLabel;

  /// Null after the tap: the button stays, disabled.
  final VoidCallback? onContinue;

  /// The speaker icon at the top right of the text bubble (Figma M-C05, C05): the
  /// Worker reads the message aloud.
  Widget _textWithSpeaker(Widget textWidget) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: textWidget),
      SpeakerButton(speak: text),
    ],
  );

  /// Figma M-C05: both bubbles are 300 wide, on the left, like every TAP Buddy
  /// bubble. The button below stays 343.
  Widget _bubble(Widget child) => Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(width: 300, child: child),
  );

  /// Desktop (Figma C05, 2189:11647): the picture bubble and the text bubble are
  /// 440 wide at the left; the picture is 408 square, the text 18 / 27, and the
  /// button 440 x 80.
  Widget _wide() => Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (image != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.classroomMessageSurface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: SizedBox(
                key: const ValueKey('reward-picture'),
                width: 408,
                height: 408,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset(image!, fit: BoxFit.contain),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.classroomMessageSurface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: _textWithSpeaker(
              EmojiText(
                text,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  height: 27 / 18,
                  color: AppTheme.textColor,
                ),
              ),
            ),
          ),
          if (buttonLabel != null) ...[
            const SizedBox(height: 16),
            AppPrimaryButton(
              label: buttonLabel!,
              onPressed: onContinue,
              desktop: true,
              labelStyle: GoogleFonts.inter(
                fontSize: 18,
                height: 24 / 18,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (AppBreakpoints.isWide(context)) return _wide();
    return Align(
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image != null) ...[
              _bubble(
                Container(
                  // Product team, 8 Dec (issue 2): the picture fills the bubble
                  // like the other art bubbles: 276 square, 12 on each side.
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.classroomMessageSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SizedBox(
                    key: const ValueKey('reward-picture'),
                    width: 276,
                    height: 276,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Image.asset(image!, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            _bubble(
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: BoxDecoration(
                  color: AppTheme.classroomMessageSurface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: _textWithSpeaker(
                  EmojiText(
                    text,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.textColor,
                    ),
                  ),
                ),
              ),
            ),
            if (buttonLabel != null) ...[
              const SizedBox(height: 14),
              // The Figma button is 343 wide (M-C05): it does not grow on a wide window.
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 343),
                  child: AppPrimaryButton(
                    label: buttonLabel!,
                    onPressed: onContinue,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
