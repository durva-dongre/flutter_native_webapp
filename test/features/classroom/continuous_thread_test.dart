import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/models/submission_answer_model.dart';

import 'support/chat_harness.dart';

/// Product feedback (2026-12): video, work and quiz are ONE conversation, and
/// the thread is never cleared between them. The only Continue is the one after
/// the video reward (design M-C05).
void main() {
  resubmitTests();
  late ChatHarness h;
  setUp(() async => h = await ChatHarness.start());
  tearDown(() async => h.close());

  bool hasButton() => h.thread.any(
    (m) =>
        m.stepId != 'VIDEO-CHECKPOINT' &&
        m.stepId != 'VIDEO-START' &&
        m.contentType == ClassChatContentType.checkpoint &&
        ((m.data['buttonLabel'] as String?) ?? '').isNotEmpty,
  );

  test(
    'Watch replaces the start page with the video chat (design M-C01, M-C03)',
    () {
      expect(h.thread.single.data['action'], 'video');
      h.controller.continueCheckpoint('video');
      h.controller.continueCheckpoint('video'); // a second tap does nothing
      expect(h.has('VIDEO-START'), isFalse, reason: 'the start page stays');
      expect(h.thread.where((m) => m.stepId == 'AF-004'), hasLength(1));
      expect(h.thread.first.stepId, 'AF-004');
    },
  );

  test('watching adds no "I watched" bubble', () async {
    h.controller.openVideo();
    await h.controller.markVideoWatched();
    expect(h.thread.where((m) => m.sender == ClassChatSender.user), isEmpty);
  });

  test(
    'after the video: the reward with Continue, the work step after it',
    () async {
      h.controller.openVideo();
      await h.controller.markVideoWatched();
      expect(h.recorder.calls, ['video']);
      expect(h.thread.last.stepId, 'VIDEO-CHECKPOINT');
      expect(h.thread.last.data['buttonLabel'], 'Continue'); // design M-C05
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(h.has('AF-007'), isFalse, reason: 'went on without a tap');

      h.controller.continueCheckpoint('video_reward');
      h.controller.continueCheckpoint(
        'video_reward',
      ); // a second tap does nothing
      final reward = h.thread.firstWhere((m) => m.stepId == 'VIDEO-CHECKPOINT');
      expect(reward.data['done'], isTrue, reason: 'Continue is disabled');
      await h.until(() => h.has('AF-007'));
      expect(h.thread.where((m) => m.stepId == 'AF-007'), hasLength(1));
      expect(h.has('AF-004'), isTrue, reason: 'the thread was cleared');
    },
  );

  test('a failed video save shows the retry bubble and no reward', () async {
    h.recorder.failVideo = true;
    h.controller.openVideo();
    await h.controller.markVideoWatched();
    expect(h.has('ERROR'), isTrue);
    expect(h.has('VIDEO-CHECKPOINT'), isFalse);
  });

  test('work, then quiz, then the end: no button, no clearing', () async {
    h.controller.openVideo();
    await h.controller.markVideoWatched();
    h.controller.continueCheckpoint('video_reward');
    await h.until(() => h.has('AF-007'));
    await h.controller.submitAssignmentAnswer(
      SubmissionAnswer.image('p.jpg', bytes: Uint8List.fromList([1, 2, 3])),
    );
    await h.startQuiz(); // the "Quiz" button of design M-C20
    await h.until(() => h.has('AF-QUIZ-QUESTION'));
    expect(h.has('AF-004'), isTrue, reason: 'the thread was cleared');
    expect(hasButton(), isFalse, reason: 'a Continue stands in the way');
    for (var i = 0; i < 2; i++) {
      await h.until(() => h.controller.isAwaitingInput);
      h.controller.submitQuizAnswer('1');
      await h.until(
        () => h.thread.where((m) => m.stepId == 'AF-QUIZ-FEEDBACK').length > i,
      );
    }
    await h.until(() => h.recorder.calls.contains('quiz'));
    expect(h.has('AF-004'), isTrue);
    expect(hasButton(), isFalse);
  });

  test(
    'after the quiz, the waiting messages come in the same thread',
    () async {
      h.controller.openVideo();
      await h.controller.markVideoWatched();
      h.controller.continueCheckpoint('video_reward');
      await h.until(() => h.has('AF-007'));
      await h.controller.submitAssignmentAnswer(
        SubmissionAnswer.image('p.jpg', bytes: Uint8List.fromList([1, 2, 3])),
      );
      await h.startQuiz();
      for (var i = 0; i < 2; i++) {
        await h.until(() => h.controller.isAwaitingInput);
        h.controller.submitQuizAnswer('1');
        await h.until(
          () =>
              h.thread.where((m) => m.stepId == 'AF-QUIZ-FEEDBACK').length > i,
        );
      }
      await h.until(() => h.has('WAITING'));
      expect(h.has('AF-004'), isTrue, reason: 'the thread was cleared');
      expect(h.has('AF-QUIZ-QUESTION'), isTrue, reason: 'the quiz is gone');
      final waiting = h.thread.firstWhere((m) => m.stepId == 'WAITING');
      expect(waiting.data['secondaryLabel'], isNull, reason: '"Check again"');
      expect(waiting.data['buttonLabel'], 'Back to Home');
    },
  );

  test(
    'work postponed, quiz done: the ask to send comes in the same thread',
    () async {
      h.controller.openVideo();
      await h.controller.markVideoWatched();
      h.controller.continueCheckpoint('video_reward');
      await h.until(() => h.has('AF-007'));
      h.controller.postponeSubmission(); // "I'll do it later"
      await h.startQuiz();
      for (var i = 0; i < 2; i++) {
        await h.until(() => h.controller.isAwaitingInput);
        h.controller.submitQuizAnswer('1');
        await h.until(
          () =>
              h.thread.where((m) => m.stepId == 'AF-QUIZ-FEEDBACK').length > i,
        );
      }
      await h.until(
        () =>
            h.thread
                .where(
                  (m) =>
                      m.stepId == 'AF-007' && m.sender == ClassChatSender.bot,
                )
                .length ==
            2,
      );
      expect(
        h.has('SHARE-WORK'),
        isFalse,
        reason: 'a full screen replaced the chat',
      );
      expect(h.has('AF-004'), isTrue, reason: 'the thread was cleared');
      expect(h.controller.isAwaitingInput, isTrue);
    },
  );
}

/// Product bug #56 / #24 (P1): after a work that was not valid, the student
/// could not send again.
void resubmitTests() {
  late ChatHarness h;
  setUp(() async => h = await ChatHarness.start(notValid: true));
  tearDown(() async => h.close());

  test('not valid: the upload box takes a new photo at once', () async {
    final box = h.thread.firstWhere((m) => m.stepId == 'NOT-VALID');
    expect(box.data['boxOnly'], isTrue);
    expect(h.controller.isAwaitingInput, isTrue);
    await h.controller.submitAssignmentAnswer(
      SubmissionAnswer.image('p.jpg', bytes: Uint8List.fromList([9, 9])),
    );
    await h.until(() => h.has('WAITING'));
    expect(h.has('NOT-VALID'), isFalse, reason: 'the old box stays');
  });
}
