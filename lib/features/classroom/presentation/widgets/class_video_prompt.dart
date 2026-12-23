import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/text/emoji_text.dart';
import '../../../../shared/widgets/speaker_button.dart';

/// The bubble above the video (design M-C03): "Watch the video by clicking on the
/// link below… and earn 10 points". It looks like every TAP Buddy bubble (Figma
/// "Message Bubble/mobile", the same as `ClassTextBubble`): 300 wide, radius 20,
/// padding 16 and 12, Body Large text. The text wraps inside the bubble. It used
/// to sit in a Row with no width limit, so on a narrow phone it was cut off.
class ClassVideoPrompt extends StatelessWidget {
  const ClassVideoPrompt({super.key, required this.text, this.audioKey});

  final String text;
  final String? audioKey;

  @override
  Widget build(BuildContext context) {
    // Desktop (Figma C03, 2189:11658): 440 wide, text 18 / 27.
    final wide = AppBreakpoints.isWide(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 440 : 300),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.classroomMessageSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: EmojiText(
                  text,
                  style: wide
                      ? GoogleFonts.inter(
                          fontSize: 18,
                          height: 27 / 18,
                          color: AppTheme.textColor,
                        )
                      : AppText.bodyLarge(),
                ),
              ),
              if (audioKey != null) SpeakerButton(audioKey: audioKey!),
            ],
          ),
        ),
      ),
    );
  }
}
