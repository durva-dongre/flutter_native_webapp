import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/activity_step.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/widgets/app_icon.dart';
import 'package:tapapp/shared/widgets/dashed_circle.dart';
import 'package:tapapp/features/classroom/presentation/widgets/activity_step_bar.dart';

/// QA bugs 8, 12 and 16: the design shows a step bar under the header on every
/// screen of the activity: 1 Watch, 2 Make, 3 Quiz, 4 Results. A finished step
/// has a check, the current one is filled, the others are grey.
ActivityStepBarState _bar({
  bool video = false,
  bool work = false,
  bool quiz = false,
  bool results = false,
  bool postponed = false,
  bool makeRequired = true,
  bool rewardOpen = false,
}) => activityStepBar(
  rewardOpen: rewardOpen,
  videoDone: video,
  workSent: work,
  quizDone: quiz,
  resultsDone: results,
  makePostponed: postponed,
  makeRequired: makeRequired,
);

void main() {
  group('which step is the current one', () {
    test('a new unit starts at Watch', () {
      final s = _bar();
      expect(s.current, ActivityStep.watch);
      expect(s.done, isEmpty);
    });

    test(
      'the video reward card is still on screen: Watch stays current (M-C05)',
      () {
        final s = _bar(video: true, rewardOpen: true);
        expect(s.current, ActivityStep.watch);
        expect(s.done, isEmpty);
      },
    );

    test('the video done: Make', () {
      final s = _bar(video: true);
      expect(s.current, ActivityStep.make);
      expect(s.done, {ActivityStep.watch});
    });

    test('the work sent: Quiz (as in M-C21: Watch and Make done)', () {
      final s = _bar(video: true, work: true);
      expect(s.current, ActivityStep.quiz);
      expect(s.done, {ActivityStep.watch, ActivityStep.make});
    });

    test('the quiz done: Results', () {
      final s = _bar(video: true, work: true, quiz: true);
      expect(s.current, ActivityStep.results);
    });

    test('everything done, results seen: nothing is current', () {
      final s = _bar(video: true, work: true, quiz: true, results: true);
      expect(s.current, isNull);
      expect(s.done.length, 4);
    });

    test('Make postponed (R-66): the quiz is the current step', () {
      final s = _bar(video: true, postponed: true);
      expect(s.current, ActivityStep.quiz);
      expect(s.done, {ActivityStep.watch});
    });

    test('Make postponed, quiz done: Make comes back, then Results', () {
      final s = _bar(video: true, postponed: true, quiz: true);
      expect(s.current, ActivityStep.make);
      expect(s.done, {ActivityStep.watch, ActivityStep.quiz});
    });

    test('a unit with no work to send: Make counts as done', () {
      final s = _bar(video: true, makeRequired: false);
      expect(s.current, ActivityStep.quiz);
      expect(s.done, contains(ActivityStep.make));
    });
  });

  // Tracker (Dec 4) and Figma "Make · later": a postponed Make is a dashed amber
  // dot with the label "Make (later)", until the work is sent.
  group('a skipped Make (later)', () {
    test('is skipped while the quiz is not done', () {
      final s = _bar(video: true, postponed: true);
      expect(s.skipped, {ActivityStep.make});
      expect(s.current, ActivityStep.quiz);
    });

    test('stays amber when it is the current step again after the quiz', () {
      final s = _bar(video: true, postponed: true, quiz: true);
      expect(s.skipped, {ActivityStep.make});
      expect(s.current, ActivityStep.make);
    });

    test('no skip when the work is sent', () {
      expect(_bar(video: true, work: true, postponed: true).skipped, isEmpty);
    });
  });

  group('the bar', () {
    Future<void> pump(WidgetTester tester, ActivityStepBarState state) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ActivityStepBar(state: state)),
          ),
        );

    testWidgets('has the four labels of the design', (tester) async {
      await pump(tester, _bar());
      for (final l in ['Watch', 'Make', 'Quiz', 'Result']) {
        expect(find.text(l), findsOneWidget);
      }
    });

    testWidgets('done steps show a check, the others their number', (
      tester,
    ) async {
      await pump(tester, _bar(video: true, work: true));
      expect(
        tester
            .widgetList<AppIcon>(find.byType(AppIcon))
            .where((i) => i.asset == AppIcons.check),
        hasLength(2),
      );
      expect(find.text('3'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('1'), findsNothing);
    });

    testWidgets(
      'a skipped Make: dashed amber dot, "Make (later)", purple lines',
      (tester) async {
        await pump(tester, _bar(video: true, postponed: true));
        expect(find.byKey(const ValueKey('step-make-skipped')), findsOneWidget);
        expect(find.text('Make'), findsNothing);
        final label = tester.widget<Text>(find.text('Make (later)'));
        expect(label.style!.fontSize, 14);
        expect(label.style!.color, const Color(0xFF9A5B00));
        final dot = tester.widget<DashedCircle>(find.byType(DashedCircle));
        expect(
          [dot.size, dot.color, dot.fill, dot.strokeWidth, dot.dash, dot.gap],
          [24, const Color(0xFFE8A13B), const Color(0xFFFCEFD6), 1.5, 3, 2],
        );
        // Watch is done and Make is passed over: both lines before Quiz are purple.
        final colors = [
          for (final c in tester.widgetList<Container>(
            find.byKey(const ValueKey('step-connector')),
          ))
            c.color,
        ];
        expect(colors, [
          const Color(0xFF5B5BD6),
          const Color(0xFF5B5BD6),
          const Color(0xFFDEDEE3),
        ]);
      },
    );

    testWidgets('exactly one step is the current one', (tester) async {
      await pump(tester, _bar(video: true));
      expect(find.byKey(const ValueKey('step-make-current')), findsOneWidget);
      expect(find.byKey(const ValueKey('step-watch-done')), findsOneWidget);
      expect(find.byKey(const ValueKey('step-quiz-todo')), findsOneWidget);
      expect(find.byKey(const ValueKey('step-results-todo')), findsOneWidget);
    });

    testWidgets('fits a 320 px phone with big text', (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(body: ActivityStepBar(state: _bar())),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  test(
    'the start page (design M-C01) has no step bar and no picture badge',
    () {
      final text = File(
        'lib/features/classroom/presentation/class_screen.dart',
      ).readAsStringSync();
      expect(text, contains('isVideoStartCheckpoint'));
      expect(
        RegExp(
          r'if \(!isVideoStartCheckpoint( && !wide)?\)\s*ActivityStepBar\(',
        ).hasMatch(text),
        isTrue,
        reason: 'the step bar shows on the start page',
      );
      expect(
        RegExp(
          r'if \(!isVideoStartCheckpoint( && !wide)?\)\s*Positioned\(',
        ).hasMatch(text),
        isTrue,
        reason: 'the picture badge shows on the start page',
      );
    },
  );

  // Tracker 19 (Figma M-C01): the whole start page is white, no grey bands.
  test('the start page (design M-C01) is white all over', () {
    final text = File(
      'lib/features/classroom/presentation/class_screen.dart',
    ).readAsStringSync();
    expect(
      RegExp(
        r'color:\s*isVideoStartCheckpoint( && !wide)?\s*\?\s*Colors\.white\s*:\s*AppTheme\.appBackground',
      ).hasMatch(text),
      isTrue,
    );
  });

  // Tracker (aarna.0 #4): the chat has 16 px at the left and right, as every
  // other page (it was 14).
  test('the chat column has 16 px at the sides', () {
    final text = File(
      'lib/features/classroom/presentation/class_screen.dart',
    ).readAsStringSync();
    expect(
      RegExp(
        r'fromLTRB\(\s*16,\s*20,\s*16,\s*PictureBadge\.clearance',
      ).hasMatch(text),
      isTrue,
    );
  });

  test('the activity screen shows the bar under the header', () {
    final text = File(
      'lib/features/classroom/presentation/class_screen.dart',
    ).readAsStringSync();
    expect(text.contains('ActivityStepBar('), isTrue);
  });

  group('tapping a step (product bugs #34 and #58)', () {
    Future<List<ActivityStep>> tapAll(
      WidgetTester tester,
      ActivityStepBarState state,
    ) async {
      final tapped = <ActivityStep>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ActivityStepBar(state: state, onStepTap: tapped.add),
          ),
        ),
      );
      for (final step in ActivityStep.values) {
        for (final kind in ['done', 'current', 'todo']) {
          final f = find.byKey(ValueKey('step-${step.name}-$kind'));
          if (f.evaluate().isNotEmpty) await tester.tap(f);
        }
      }
      return tapped;
    }

    testWidgets('a finished step and the current step can be tapped', (
      tester,
    ) async {
      final tapped = await tapAll(tester, _bar(video: true, work: true));
      expect(tapped, [
        ActivityStep.watch,
        ActivityStep.make,
        ActivityStep.quiz, // the current one
      ]);
    });

    testWidgets('a step that is not reached yet does nothing', (tester) async {
      final tapped = await tapAll(tester, _bar());
      expect(tapped, [ActivityStep.watch]); // only the current one
    });
  });

  // Figma "Step tracker" (Class Header mobile v3). Product bug #38 (the text of
  // the progress bar).
  group('the Figma step tracker', () {
    Future<void> pumpBar(
      WidgetTester tester,
      ActivityStepBarState state,
    ) async {
      tester.view.physicalSize = const Size(375, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ActivityStepBar(state: state)),
        ),
      );
    }

    // Watch done, Make done, Quiz current, Results next.
    ActivityStepBarState mixed() => _bar(video: true, work: true);
    TextStyle style(WidgetTester t, String text) =>
        t.widget<Text>(find.text(text)).style!;
    Container dot(WidgetTester t, String key) => t.widget<Container>(
      find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Container),
          )
          .first,
    );

    testWidgets(
      'labels are Label 14 / 500: dark purple when current, else grey',
      (tester) async {
        await pumpBar(tester, mixed());
        for (final l in ['Watch', 'Make', 'Quiz', 'Result']) {
          final st = style(tester, l);
          expect(
            [st.fontSize, st.fontWeight],
            [14, FontWeight.w500],
            reason: l,
          );
        }
        expect(style(tester, 'Quiz').color, const Color(0xFF3E3EA8)); // current
        expect(style(tester, 'Watch').color, const Color(0xFF6E6E7A)); // done
        expect(style(tester, 'Result').color, const Color(0xFF6E6E7A)); // next
      },
    );

    testWidgets('the dots: current 32 with a 4 px ring, the others 24', (
      tester,
    ) async {
      await pumpBar(tester, mixed());
      expect(
        tester.getSize(find.byKey(const ValueKey('step-quiz-current'))).height,
        greaterThanOrEqualTo(32),
      );
      final current =
          dot(tester, 'step-quiz-current').decoration! as BoxDecoration;
      expect(current.color, const Color(0xFF5B5BD6));
      expect((current.border! as Border).top.width, 4);
      expect((current.border! as Border).top.color, const Color(0xFFE8E8FB));
      final done = dot(tester, 'step-watch-done');
      expect(
        [done.constraints!.maxWidth, done.constraints!.maxHeight],
        [24, 24],
      );
      final next = dot(tester, 'step-results-todo');
      expect(
        [next.constraints!.maxWidth, next.constraints!.maxHeight],
        [24, 24],
      );
      final border = (next.decoration! as BoxDecoration).border! as Border;
      expect(
        [border.top.width, border.top.color],
        [1.5, const Color(0xFFC3C3CC)],
      );
    });

    testWidgets(
      'numbers: Label 14 white when current, Caption 12 grey when next',
      (tester) async {
        await pumpBar(tester, mixed());
        final current = style(tester, '3');
        expect([current.fontSize, current.fontWeight], [14, FontWeight.w500]);
        expect(current.color, Colors.white);
        final next = style(tester, '4');
        expect([next.fontSize, next.fontWeight], [12, FontWeight.w400]);
        expect(next.color, const Color(0xFF6E6E7A));
      },
    );

    testWidgets(
      'the connectors are 2 high: purple after a done step, else grey',
      (tester) async {
        await pumpBar(tester, mixed());
        final lines = tester
            .widgetList<Container>(find.byKey(const ValueKey('step-connector')))
            .toList();
        expect(lines, hasLength(3));
        Color color(Container c) =>
            c.color ?? (c.decoration! as BoxDecoration).color!;
        expect(lines.map(color).toList(), const [
          Color(0xFF5B5BD6), // Watch done
          Color(0xFF5B5BD6), // Make done
          Color(0xFFDEDEE3), // Quiz is not done
        ]);
        expect(
          tester
              .getSize(find.byKey(const ValueKey('step-connector')).first)
              .height,
          2,
        );
      },
    );
  });
}
