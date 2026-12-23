import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_message_content.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_section_checkpoint.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_video_reward_card.dart';

import 'support/chat_harness.dart';

/// Figma "KEEP Lets begin" (M-C20) and "KEEP Wow champ" (M-C22): a grey bubble
/// (#EEEEF1, radius 14, 300 wide) with the picture, 276
/// square. No avatar and no button.
void main() {
  Future<void> pump(
    WidgetTester tester,
    String action, {
    String label = '',
    String? image = 'assets/class-screen/lets_begin.png',
  }) async {
    final h = (await tester.runAsync(ChatHarness.start))!;
    addTearDown(() => tester.runAsync(h.close));
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final message = ClassChatMessage(
      id: 'art',
      stepId: 'QUIZ-START-ART',
      sender: ClassChatSender.bot,
      contentType: ClassChatContentType.checkpoint,
      text: '',
      data: {'image': ?image, 'buttonLabel': label, 'action': action},
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16), // as in the chat
              child: ClassCheckpointCard(
                message: message,
                controller: h.controller,
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final action in [
    'quiz_begin_art',
    'quiz_complete_art',
    'wrong_submission_art',
  ]) {
    testWidgets('$action: a plain grey bubble with only the picture', (
      tester,
    ) async {
      await pump(tester, action);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(ClassTapBuddyOrb), findsNothing);
      final bubble = find.byKey(const ValueKey('art-bubble'));
      final d = tester.widget<Container>(bubble).decoration! as BoxDecoration;
      expect(d.color, const Color(0xFFEEEEF1));
      expect(d.borderRadius, BorderRadius.circular(14));
      expect(tester.getSize(bubble).width, 300);
      expect(tester.getSize(find.byType(Image)), const Size(276, 276));
      // Same grey on the left and on the right (tester, 9 Dec: the left looked
      // fatter, because it was 12 against 11).
      final pic = tester.getRect(find.byType(Image));
      final box = tester.getRect(bubble);
      expect(pic.left - box.left, box.right - pic.right);
    });
  }

  // Figma "Secondary Button/mobile-56" (M-C20 "Quiz", M-C26 "Yes Yes Yes"): a
  // 56 high lavender button with Label Large text. No orb, no white card.
  for (final c in [
    ('quiz_start', 'Quiz'),
    ('results_points', 'Yes Yes Yes 😍'),
  ]) {
    testWidgets('${c.$1}: a plain 56 high secondary button', (tester) async {
      await pump(tester, c.$1, label: c.$2, image: null);
      expect(find.byType(ClassTapBuddyOrb), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      final button = find.ancestor(
        of: find.text(c.$2),
        matching: find.byType(FilledButton),
      );
      expect(tester.getSize(button).height, 56);
      expect(tester.getSize(button).width, 343);
    });
  }

  // Tracker (Dec 4): coming back after the video was watched (no points picture)
  // showed the big orb card. It is a chat bubble and Continue, as after the
  // first watch (Figma M-C05).
  testWidgets('video_reward with no picture: a bubble and Continue, no orb', (
    tester,
  ) async {
    final h = (await tester.runAsync(ChatHarness.start))!;
    addTearDown(() => tester.runAsync(h.close));
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final message = ClassChatMessage(
      id: 'vr',
      stepId: 'VIDEO-CHECKPOINT',
      sender: ClassChatSender.bot,
      contentType: ClassChatContentType.checkpoint,
      text: 'Points are given only the first time you watch the video',
      data: const {'buttonLabel': 'Continue', 'action': 'video_reward'},
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ClassCheckpointCard(
                message: message,
                controller: h.controller,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ClassTapBuddyOrb), findsNothing);
    expect(find.byType(ClassVideoRewardCard), findsOneWidget);
    expect(find.byKey(const ValueKey('reward-picture')), findsNothing);
    expect(find.textContaining('Points are given only'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}
