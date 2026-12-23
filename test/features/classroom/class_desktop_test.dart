import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/activity_step.dart';
import 'package:tapapp/features/classroom/providers/class_chat_controller.dart';
import 'package:tapapp/shared/text/emoji_text.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_message_content.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_quiz_cards.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_results_cards.dart';
import 'package:tapapp/shared/widgets/app_tonal_button.dart';
import 'package:tapapp/features/classroom/presentation/widgets/quiz_toast.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_header_desktop.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_section_checkpoint.dart';
import 'package:tapapp/features/classroom/presentation/widgets/picture_panel_desktop.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// Figma desktop Class shell (1440): header 2189:11796, panel 1984:29680,
/// start page 2189:11667.
Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
  await tester.pump();
}

ClassHeaderDesktop _header({required bool steps}) => ClassHeaderDesktop(
  title: 'Get Ready For ScratchJr',
  points: 5,
  stepState: const ActivityStepBarState(
    done: {ActivityStep.watch},
    current: ActivityStep.make,
  ),
  showSteps: steps,
  onBack: () {},
  onAskTap: () {},
);

class _FakeController extends Fake implements ClassChatController {}

void main() {
  testWidgets('header: 86 high, 120 at the sides, 28 step dots', (t) async {
    await _pump(t, SizedBox(width: 1440, child: _header(steps: true)));
    // Figma 2189:11796: 16 + 54 (lockup tile row) + 16 = 86.
    expect(
      t.getSize(find.byKey(const ValueKey('class-header-desktop'))).height,
      closeTo(86, 0.5),
    );
    expect(t.getTopLeft(find.byKey(const ValueKey('class-back'))).dx, 120);
    expect(
      t.getSize(find.byKey(const ValueKey('class-back'))),
      const Size(48, 48),
    );
    expect(find.byKey(const ValueKey('step-watch-done')), findsOneWidget);
    expect(find.byKey(const ValueKey('step-make-current')), findsOneWidget);
    expect(find.byKey(const ValueKey('step-connector-0')), findsOneWidget);
    expect(
      t.getSize(find.byKey(const ValueKey('step-connector-0'))),
      const Size(24, 2),
    );
  });

  testWidgets('header, start page: the name, no tracker', (t) async {
    await _pump(t, SizedBox(width: 1440, child: _header(steps: false)));
    expect(find.text('Get Ready For ScratchJr'), findsOneWidget);
    expect(find.byKey(const ValueKey('class-tracker')), findsNothing);
  });

  group('picture panel', () {
    for (final (pieces, bars) in [(0, 0), (1, 1), (2, 2), (3, 3), (4, 4)]) {
      testWidgets('$pieces pieces: 240 wide, $bars filled bars', (t) async {
        await _pump(t, PicturePanelDesktop(unitIndex: 0, pieces: pieces));
        expect(
          t.getSize(find.byKey(const ValueKey('picture-panel'))).width,
          240,
        );
        expect(
          t.getSize(find.byKey(const ValueKey('picture-panel'))).height,
          lessThan(450),
          reason: 'not as tall as the screen',
        );
        expect(
          find.byKey(const ValueKey('panel-bar-0-on')),
          bars > 0 ? findsOneWidget : findsNothing,
        );
        for (var i = 0; i < 4; i++) {
          expect(
            find.byKey(ValueKey('panel-bar-$i-${i < bars ? 'on' : 'off'}')),
            findsOneWidget,
          );
        }
        expect(
          t
              .getSize(
                find
                        .byKey(const ValueKey('panel-bar-0-${'off'}'))
                        .evaluate()
                        .isEmpty
                    ? find.byKey(const ValueKey('panel-bar-0-on'))
                    : find.byKey(const ValueKey('panel-bar-0-off')),
              )
              .height,
          6,
        );
      });
    }
  });

  testWidgets('start page: orb 320, text 28, button 360 x 80', (t) async {
    await _pump(
      t,
      SizedBox(
        width: 1200,
        height: 800,
        child: ClassSectionCheckpoint(
          kind: ClassSectionCheckpointKind.video,
          text: 'Hello',
          buttonLabel: "Let's go",
          onPressed: () {},
          fillAvailableHeight: true,
        ),
      ),
    );
    expect(t.getSize(find.byType(ClassTapBuddyOrb)), const Size(320, 320));
    expect(t.widget<Text>(find.text('Hello')).style!.fontSize, 28);
    final button = find.ancestor(
      of: find.text("Let's go"),
      matching: find.byType(SizedBox),
    );
    expect(t.getSize(button.first).width, 360);
    // 44 from the orb to the text.
    expect(
      t.getTopLeft(find.text('Hello')).dy -
          t.getBottomLeft(find.byType(ClassTapBuddyOrb)).dy,
      closeTo(44, 1),
    );
  });

  testWidgets('bubbles: 440 wide, text 18 / 27 (Figma 225:4492)', (t) async {
    await _pump(
      t,
      const Column(
        children: [
          ClassTextBubble(text: 'Hi champ', isUser: false),
          ClassTextBubble(text: 'A game', isUser: true),
        ],
      ),
    );
    final bubbles = find.byType(ClassTextBubble);
    final buddy = find.descendant(
      of: bubbles.at(0),
      matching: find.byType(Container),
    );
    expect(t.getSize(buddy.first).width, 440);
    expect(t.getSize(bubbles.at(1)).width, 440);
    expect(
      t.widget<EmojiText>(find.byType(EmojiText).first).style.fontSize,
      18,
    );
  });

  testWidgets('quiz: question and answers 800 wide, labels 18 medium', (
    t,
  ) async {
    await _pump(
      t,
      SizedBox(
        width: 856,
        child: ClassQuizQuestionCard(
          message: const ClassChatMessage(
            id: 'q',
            stepId: 'quiz',
            sender: ClassChatSender.bot,
            contentType: ClassChatContentType.quizQuestion,
            data: {
              'questionIndex': 0,
              'question': 'Which?',
              'options': {'a': 'A story', 'b': 'A game'},
            },
          ),
          awaiting: true,
          onAnswer: (_) {},
        ),
      ),
    );
    expect(t.getSize(find.byKey(const ValueKey('quiz-question'))).width, 800);
    expect(
      t.getSize(find.byKey(const ValueKey('quiz-option-a'))),
      const Size(800, 52),
    );
    final label = t.widget<Text>(find.text('A story'));
    expect(label.style!.fontSize, 18);
    expect(label.style!.fontWeight, FontWeight.w500);
  });

  testWidgets('toast: 300 x 80, 12 from the right, 70 under the top', (
    t,
  ) async {
    final messages = <ClassChatMessage>[];
    final notifier = ChangeNotifier();
    await _pump(
      t,
      SizedBox(
        width: 1440,
        height: 600,
        child: QuizToastLayer(
          listenable: notifier,
          points: 1,
          messages: () => messages,
          child: const SizedBox.expand(),
        ),
      ),
    );
    messages.add(
      const ClassChatMessage(
        id: 'f',
        stepId: 'quiz',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.quizFeedback,
        data: {'isCorrect': true},
      ),
    );
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    notifier.notifyListeners();
    await t.pump(const Duration(milliseconds: 300));
    final box = find.byKey(const ValueKey('quiz-toast'));
    expect(t.getSize(box), const Size(300, 80));
    expect(find.text('+1 points'), findsOneWidget);
    expect(t.getTopRight(box), const Offset(1440 - 12, 70));
    await t.pump(const Duration(seconds: 4));
    await t.pump(const Duration(milliseconds: 300));
  });

  testWidgets('connection error: art 400, Retry 508 x 80', (t) async {
    await _pump(
      t,
      SizedBox(
        width: 1200,
        child: ClassOfflineCard(name: 'Aarav', onRetry: () {}),
      ),
    );
    expect(
      t.getSize(find.byKey(const ValueKey('offline-art'))),
      const Size(400, 400),
    );
    expect(
      t
          .getSize(
            find
                .ancestor(
                  of: find.text('Try again'),
                  matching: find.byType(SizedBox),
                )
                .first,
          )
          .width,
      508,
    );
  });

  testWidgets('panel, 3 pieces: "Just 1 piece left!" with the next action', (
    t,
  ) async {
    await _pump(t, const PicturePanelDesktop(unitIndex: 0, pieces: 3));
    expect(find.textContaining('Just 1 piece left!'), findsOneWidget);
    expect(find.textContaining('See your results to get it.'), findsOneWidget);
  });

  testWidgets(
    '"I\'ll do it later": at the left, as wide as its text, 48 high',
    (t) async {
      await _pump(
        t,
        SizedBox(width: 856, child: ClassDoLaterButton(onPressed: () {})),
      );
      final box = find.byType(AppTonalButton);
      expect(t.getTopLeft(box).dx, 0);
      expect(t.getSize(box).height, 48);
      expect(t.getSize(box).width, lessThan(300));
    },
  );

  testWidgets('quiz start button: 360 x 80, #D2D2F7 at rest, at the left', (
    t,
  ) async {
    await _pump(
      t,
      SizedBox(
        width: 856,
        child: ClassCheckpointCard(
          message: const ClassChatMessage(
            id: 'c',
            stepId: 'quiz',
            sender: ClassChatSender.bot,
            contentType: ClassChatContentType.checkpoint,
            data: {'action': 'quiz_start', 'buttonLabel': 'Quiz'},
          ),
          controller: _FakeController(),
        ),
      ),
    );
    final box = find.byType(AppTonalButton);
    expect(t.getSize(box), const Size(360, 80));
    expect(t.getTopLeft(box).dx, 0);
    expect(t.widget<AppTonalButton>(box).background, const Color(0xFFD2D2F7));
  });

  testWidgets('toast at 900 wide: over the puzzle rail, at the right', (
    t,
  ) async {
    t.view.physicalSize = const Size(900, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    final messages = <ClassChatMessage>[];
    final notifier = ChangeNotifier();
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: QuizToastLayer(
            listenable: notifier,
            messages: () => messages,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    messages.add(
      const ClassChatMessage(
        id: 'f',
        stepId: 'quiz',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.quizFeedback,
        data: {'isCorrect': true},
      ),
    );
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    notifier.notifyListeners();
    await t.pump(const Duration(milliseconds: 300));
    final box = find.byKey(const ValueKey('quiz-toast'));
    expect(t.getTopRight(box), const Offset(900 - 12, 70));
    await t.pump(const Duration(seconds: 4));
    await t.pump(const Duration(milliseconds: 300));
  });
}
