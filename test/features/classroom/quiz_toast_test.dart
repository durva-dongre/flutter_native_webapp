import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/presentation/widgets/quiz_toast.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// PM, Dec 2026: a right quiz answer is a toast (Figma M-C21 "Quiz Toast": a
/// floating 300 x 80 card, #E4F5EA, radius 20, padding 24, an emoji 24 and
/// "Correct Answer!" 18/600), under the step bar. It goes away by itself.
ClassChatMessage _feedback(
  String id, {
  required bool correct,
  String? explanation,
}) => ClassChatMessage(
  id: id,
  stepId: 'AF-QUIZ-FEEDBACK',
  sender: ClassChatSender.bot,
  contentType: ClassChatContentType.quizFeedback,
  data: {'isCorrect': correct, 'explanation': ?explanation},
);

void main() {
  Widget app(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  group('the toast card', () {
    testWidgets(
      'looks like the Figma: 300 x 80, green, radius 20, padding 24',
      (tester) async {
        await tester.pumpWidget(app(const Center(child: QuizToast())));
        final card = find.byKey(const ValueKey('quiz-toast'));
        expect(tester.getSize(card), const Size(300, 80));
        final box = tester.widget<Container>(card);
        final d = box.decoration! as BoxDecoration;
        expect(d.color, const Color(0xFFE4F5EA));
        expect(d.borderRadius, BorderRadius.circular(20));
        expect(box.padding, const EdgeInsets.all(24));
        final emoji = tester.widget<Text>(find.text('🎉')).style!;
        expect([emoji.fontSize, emoji.fontWeight], [24, FontWeight.w700]);
        final title = tester.widget<Text>(find.text('Correct Answer!')).style!;
        expect([title.fontSize, title.fontWeight], [18, FontWeight.w600]);
        expect(title.color, const Color(0xFF1C1C21));
      },
    );

    testWidgets('shows no points: the Worker gives them (R-41)', (
      tester,
    ) async {
      await tester.pumpWidget(app(const Center(child: QuizToast())));
      expect(find.textContaining('points'), findsNothing);
    });
  });

  group('which feedback is a toast', () {
    test('a right answer without an explanation is only a toast', () {
      expect(isToastOnlyFeedback(_feedback('1', correct: true)), isTrue);
      expect(
        isToastOnlyFeedback(_feedback('1', correct: true, explanation: '')),
        isTrue,
      );
    });

    test('a right answer with an explanation stays in the chat too', () {
      expect(
        isToastOnlyFeedback(_feedback('1', correct: true, explanation: 'Why')),
        isFalse,
      );
    });

    test('a wrong answer stays in the chat', () {
      expect(isToastOnlyFeedback(_feedback('1', correct: false)), isFalse);
    });
  });

  group('the toast layer', () {
    late List<ClassChatMessage> messages;
    late ChangeNotifier changes;

    Future<void> pump(WidgetTester tester) => tester.pumpWidget(
      app(
        QuizToastLayer(
          listenable: changes,
          messages: () => messages,
          child: const SizedBox.expand(key: ValueKey('chat')),
        ),
      ),
    );

    setUp(() {
      messages = [];
      changes = ChangeNotifier();
    });

    void add(ClassChatMessage m) {
      messages = [...messages, m];
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      changes.notifyListeners();
    }

    testWidgets('a right answer shows the toast, 8 under the top', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await pump(tester);
      expect(find.byKey(const ValueKey('quiz-toast')), findsNothing);
      add(_feedback('1', correct: true));
      await tester.pump(const Duration(milliseconds: 300));
      final card = tester.getRect(find.byKey(const ValueKey('quiz-toast')));
      expect(card.top, 8);
      expect(card.center.dx, 187.5); // centred on a phone (375 wide)
    });

    testWidgets('it goes away by itself after a few seconds', (tester) async {
      await pump(tester);
      add(_feedback('1', correct: true));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const ValueKey('quiz-toast')), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('quiz-toast')), findsNothing);
    });

    testWidgets('a tap closes it', (tester) async {
      await pump(tester);
      add(_feedback('1', correct: true));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('quiz-toast')));
      await tester.pump(); // the fade-out starts on this frame
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('quiz-toast')), findsNothing);
    });

    testWidgets('a wrong answer shows no toast', (tester) async {
      await pump(tester);
      add(_feedback('1', correct: false));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('quiz-toast')), findsNothing);
    });

    testWidgets('answers already in the chat (a reopen) show no toast', (
      tester,
    ) async {
      messages = [_feedback('old', correct: true)];
      await pump(tester);
      changes.notifyListeners(); // ignore: invalid_use_of_protected_member
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('quiz-toast')), findsNothing);
    });

    testWidgets('each right answer gets its own toast, never twice', (
      tester,
    ) async {
      await pump(tester);
      add(_feedback('1', correct: true));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 400));
      changes.notifyListeners(); // ignore: invalid_use_of_protected_member
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('quiz-toast')),
        findsNothing,
        reason: 'the same message does not toast again',
      );
      add(_feedback('2', correct: true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('quiz-toast')), findsOneWidget);
    });
  });

  // The class screen is private widgets, so (as for the other screen rules) the
  // wiring is checked in its source.
  test(
    'the class screen shows the toast and keeps that feedback out of the chat',
    () {
      final text = File(
        'lib/features/classroom/presentation/class_screen.dart',
      ).readAsStringSync();
      expect(text, contains('QuizToastLayer('));
      expect(
        RegExp(
          r'if \(!isToastOnlyFeedback\(message\)\)\s*_row\(message\)',
        ).hasMatch(text),
        isTrue,
      );
    },
  );
}
