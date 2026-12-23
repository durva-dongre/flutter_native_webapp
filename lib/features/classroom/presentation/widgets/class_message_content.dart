import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_theme.dart';
import '../../models/class_chat_message_model.dart';
import '../../providers/class_chat_controller.dart';
import 'class_quiz_cards.dart';
import 'class_results_cards.dart';
import 'class_section_checkpoint.dart';
import 'class_submission_card.dart';
import 'class_submitted_preview.dart';
import 'class_video_reward_card.dart';
import 'class_video_card.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/speaker_button.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_tonal_button.dart';
import '../../../../shared/text/emoji_text.dart';
import '../../../../shared/text/first_name.dart';

class ClassMessageContent extends StatelessWidget {
  const ClassMessageContent({
    super.key,
    required this.message,
    required this.controller,
    required this.isUser,
  });

  final ClassChatMessage message;
  final ClassChatController controller;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    switch (message.contentType) {
      case ClassChatContentType.text:
      case ClassChatContentType.unitTransition:
        return ClassTextBubble(
          text: message.text ?? '',
          isUser: isUser,
          isWarning: message.data['warning'] == true,
          audioKey: message.data['audio'] as String?,
          speak: message.data['speak'] == true,
        );
      case ClassChatContentType.checkpoint:
        return ClassCheckpointCard(message: message, controller: controller);
      case ClassChatContentType.video:
        return ClassVideoCard(
          key: ValueKey('video_${message.id}'),
          message: message,
          controller: controller,
        );
      case ClassChatContentType.submission:
        return ClassSubmissionCard(
          key: ValueKey('submission_${message.id}'),
          message: message,
          controller: controller,
        );
      case ClassChatContentType.submissionAnswerEcho:
        // The photo or video the student sent has its own bubble.
        if (message.data['isPreview'] == true) {
          return ClassSubmittedPreview(
            bytes: message.data['previewBytes'] as Uint8List?,
            isVideo: message.data['isVideo'] == true,
            progress: controller.uploadProgress,
          );
        }
        return ClassTextBubble(text: message.text ?? '', isUser: true);
      case ClassChatContentType.submissionReview:
        return ClassSubmissionReviewCard(message: message);
      case ClassChatContentType.submissionReward:
        return ClassSubmissionRewardCard(message: message);
      case ClassChatContentType.quizQuestion:
        return isUser
            ? ClassTextBubble(text: message.text ?? '', isUser: true)
            : ClassQuizQuestionCard(
                key: ValueKey('quiz_${message.id}'),
                message: message,
                awaiting: controller.isAwaitingInput,
                onAnswer: controller.submitQuizAnswer,
              );
      case ClassChatContentType.quizAnswerEcho:
        return ClassTextBubble(text: message.text ?? '', isUser: true);
      case ClassChatContentType.quizFeedback:
        return ClassQuizFeedbackCard(message: message);
      case ClassChatContentType.quizSummary:
        return ClassQuizSummaryCard(message: message);
      case ClassChatContentType.sessionEnd:
        return const SizedBox.shrink();
      case ClassChatContentType.errorRetry:
        return ClassErrorRetryCard(message: message, controller: controller);
      case ClassChatContentType.loading:
        return const SizedBox.shrink();
    }
  }
}

class ClassCheckpointCard extends StatelessWidget {
  const ClassCheckpointCard({
    super.key,
    required this.message,
    required this.controller,
    this.fillAvailableHeight = false,
  });

  final ClassChatMessage message;
  final ClassChatController controller;
  final bool fillAvailableHeight;

  @override
  Widget build(BuildContext context) {
    final image = message.data['image'] as String?;
    final buttonLabel = message.data['buttonLabel'] as String? ?? 'Continue';
    final action = message.data['action'] as String? ?? '';

    // The screens after the work (design M-C23 to M-C27).
    if (message.data['bare'] == true) {
      return ClassChoiceButtons(
        primaryLabel: buttonLabel,
        onPrimary: () => controller.continueCheckpoint(action),
        secondaryLabel: message.data['secondaryLabel'] as String?,
        onSecondary: () => controller.continueCheckpoint(
          message.data['secondaryAction'] as String? ?? '',
        ),
      );
    }
    // Figma "Secondary Button/mobile-56": "Quiz" (M-C20), "Yes Yes Yes" (M-C26).
    if (action == 'results_points' || action == 'quiz_start') {
      // Desktop (Figma C20, 2189:11834): 360 x 80 at the left, radius 20, label
      // 18 / 24 medium, and it is #D2D2F7 at rest (the drawn state is "hover").
      if (AppBreakpoints.isWide(context)) {
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 360,
            child: AppTonalButton(
              label: buttonLabel,
              height: 80,
              radius: 20,
              desktop: true,
              background: const Color(0xFFD2D2F7),
              onPressed: () => controller.continueCheckpoint(action),
            ),
          ),
        );
      }
      return SizedBox(
        width: double.infinity,
        child: AppTonalButton(
          label: buttonLabel,
          height: 56,
          onPressed: () => controller.continueCheckpoint(action),
        ),
      );
    }
    if (action == 'results_done' && image != null) {
      return ClassYouWonCard(
        image: image,
        label: message.data['pointsLabel'] as String? ?? '',
        points: message.data['points'] as int? ?? 0,
        buttonLabel: buttonLabel,
        onContinue: () => controller.continueCheckpoint(action),
      );
    }

    if (action == 'video' ||
        action == 'submission' ||
        action == 'submission_retry' ||
        action == 'not_today' ||
        action == 'quiz') {
      // Desktop (Figma S-08 v2.1, 2189:11455): a chat bubble, the drop zone, and a
      // "Not today" button, all in the chat (not a pop-up). The orb page stays for
      // the start screen only.
      if (AppBreakpoints.isWide(context) &&
          !fillAvailableHeight &&
          action != 'video' &&
          action != 'quiz') {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClassTextBubble(
              text: message.text ?? '',
              isUser: false,
              audioKey: message.data['audio'] as String?,
            ),
            const SizedBox(height: 16),
            ClassResendCard(
              addLabel: buttonLabel,
              laterLabel: message.data['secondaryLabel'] as String?,
              onAdd: () => controller.continueCheckpoint(action),
              onLater: () => controller.continueCheckpoint(
                message.data['secondaryAction'] as String? ?? '',
              ),
            ),
          ],
        );
      }
      if (AppBreakpoints.isWide(context) && !fillAvailableHeight) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClassTextBubble(text: message.text ?? '', isUser: false),
            const SizedBox(height: 12),
            ClassChoiceButtons(
              primaryLabel: buttonLabel,
              onPrimary: () => controller.continueCheckpoint(action),
            ),
          ],
        );
      }
      return ClassSectionCheckpoint(
        kind: switch (action) {
          'video' => ClassSectionCheckpointKind.video,
          'quiz' => ClassSectionCheckpointKind.quiz,
          _ => ClassSectionCheckpointKind.submission,
        },
        text: message.text ?? '',
        buttonLabel: buttonLabel,
        onPressed: () => controller.continueCheckpoint(action),
        fillAvailableHeight: fillAvailableHeight,
        audioKey: message.data['audio'] as String?,
        hearAgain: action == 'video' && fillAvailableHeight,
        secondaryLabel: message.data['secondaryLabel'] as String?,
        onSecondary: () => controller.continueCheckpoint(
          message.data['secondaryAction'] as String? ?? '',
        ),
      );
    }

    if ((action == 'quiz_begin_art' ||
            action == 'quiz_complete_art' ||
            action == 'wrong_submission_art') &&
        image != null) {
      // Figma "KEEP Lets begin" and "KEEP Wow champ": a grey bubble, 300 wide,
      // radius 14, the picture 276 square (the Figma 277) with 12 on each side
      // and 8 from the top: the same grey on the left and the right.
      // Desktop (Figma C25A): 440 wide, a 408 picture, padding 16/12.
      final wide = AppBreakpoints.isWide(context);
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('art-bubble'),
          width: wide ? 440 : 300,
          padding: wide
              ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: wide
                ? const Color(0xFFEEEEF1)
                : AppTheme.classroomMessageSurface,
            borderRadius: wide
                ? const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(1),
                  )
                : BorderRadius.circular(14),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Image.asset(
              image,
              width: wide ? 408 : 276,
              height: wide ? 408 : 276,
              fit: BoxFit.contain,
            ),
          ),
        ),
      );
    }

    if (action == 'video_reward') {
      return ClassVideoRewardCard(
        image: image,
        text: message.text ?? '',
        buttonLabel: buttonLabel,
        onContinue: message.data['done'] == true
            ? null
            : () => controller.continueCheckpoint(action),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E7EF)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ClassTapBuddyOrb(),
          if (image != null) ...[
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 230, maxWidth: 360),
              child: Image.asset(
                image,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Text(
              message.text ?? '',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 18,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF2C2C34),
              ),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: 280,
            child: AppPrimaryButton(
              label: buttonLabel,
              onPressed: action.isEmpty
                  ? null
                  : () => controller.continueCheckpoint(action),
            ),
          ),
        ],
      ),
    );
  }
}

class ClassTextBubble extends StatelessWidget {
  const ClassTextBubble({
    super.key,
    required this.text,
    required this.isUser,
    this.isMuted = false,
    this.isWarning = false,
    this.audioKey,
    this.speak = false,
  });

  final String text;
  final bool isUser;
  final bool isMuted;

  /// The app text key of the clip. The speaker icon shows when the clip exists in
  /// the app language (Figma M-C03: top right of the bubble).
  final String? audioKey;

  /// The Worker reads [text] aloud when the icon is tapped (no bundled clip).
  final bool speak;

  /// A pink bubble: the work was not valid (design M-C25).
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    // Figma "Message Bubble/mobile": radius 20, padding 12 and 16, 300 wide for
    // every message (it shrinks only when the phone is narrower).
    // Desktop (Figma "Message Bubble/desktop", 225:4492): 440 wide, text 18 / 27,
    // the sent bubble has a sharp bottom right corner and a 24 double tick.
    final wide = AppBreakpoints.isWide(context);
    final style = wide
        ? GoogleFonts.inter(
            fontSize: 18,
            height: 27 / 18,
            color: AppTheme.textColor,
          )
        : AppText.bodyLarge();
    if (isUser) {
      return Container(
        width: wide ? 440 : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFE4F5EA), // Figma bubble-user
          borderRadius: wide
              ? const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(1),
                )
              : BorderRadius.circular(20),
        ),
        // The double tick of a sent message sits at the bottom right (M-C19).
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(child: EmojiText(text, style: style)),
            const SizedBox(width: 8),
            AppIcon(
              AppIcons.checkDouble,
              size: wide ? 24 : 16,
              color: Color(0xFFC3C3CC), // Figma border-strong
            ),
          ],
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 440 : 300),
        child: Container(
          width: double
              .infinity, // fills the 300 (440), so every bubble is as wide
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isWarning
                ? const Color(0xFFFAE6E6) // Figma M-C25
                : AppTheme.classroomMessageSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: EmojiText(
                  text,
                  style: isMuted
                      ? style.copyWith(fontStyle: FontStyle.italic)
                      : style,
                ),
              ),
              if (audioKey != null) SpeakerButton(audioKey: audioKey!),
              if (speak) SpeakerButton(speak: text),
            ],
          ),
        ),
      ),
    );
  }
}

class ClassErrorRetryCard extends StatelessWidget {
  const ClassErrorRetryCard({
    super.key,
    required this.message,
    required this.controller,
  });

  final ClassChatMessage message;
  final ClassChatController controller;

  @override
  Widget build(BuildContext context) {
    return ClassOfflineCard(
      name: firstName(controller.studentName),
      onRetry: controller.retryAfterError,
    );
  }
}
