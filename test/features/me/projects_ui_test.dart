import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/core/theme/app_theme.dart';
import 'package:tapapp/domain/me/my_projects.dart';
import 'package:tapapp/domain/progress/progress_models.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';
import 'package:tapapp/features/me/presentation/project_journey.dart';
import 'package:tapapp/features/me/presentation/project_sheet.dart';
import 'package:tapapp/shared/widgets/app_icon.dart';
import 'package:tapapp/shared/widgets/dashed_circle.dart';

/// Design M-ME-01: the project path, the bottom sheet and the project page.
MyProject _p(
  String name,
  FeedbackStage stage, {
  String? feedback,
  DateTime? at,
  String? url,
}) => MyProject(
  unitName: name,
  assignmentId: 'AS-$name',
  stage: stage,
  feedback: feedback,
  createdAt: at,
  viewUrl: url,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pump();
}

/// A full page has its own scrolling: it is shown as it is.
Future<void> _pumpPage(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(420, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: page),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('the path', () {
    final projects = [
      _p('Paper Circuit', FeedbackStage.valid),
      _p('Robot Hand', FeedbackStage.waiting),
      _p('Solar Car', FeedbackStage.notSent),
      _p('Art from Waste', FeedbackStage.notSent),
    ];

    testWidgets('title, count, hint, and each kind of node', (tester) async {
      await _pump(
        tester,
        ProjectJourney(
          projects: projects,
          studentName: 'Aarav Kumar',
          onOpen: (_) {},
          onStart: () {},
        ),
      );
      expect(find.text('Projects this year'), findsOneWidget);
      expect(find.text('1'), findsWidgets); // the counter: the number ...
      expect(find.text('/ 4 done'), findsOneWidget); // ... and the rest
      expect(
        find.text('Tap a project to see your work and TAP Buddy’s reply 👆'),
        findsOneWidget,
      );
      expect(find.text('Paper Circuit'), findsOneWidget); // done
      expect(find.text('Feedback given'), findsOneWidget);
      expect(find.text('Robot Hand'), findsOneWidget); // current
      expect(find.text('Waiting for TAP Buddy’s reply'), findsOneWidget);
      expect(find.text('You are here'), findsOneWidget);
      // The ones after it are locked: only "Project 3", no name.
      expect(find.text('Project 3'), findsOneWidget);
      expect(find.text('Project 4'), findsOneWidget);
      expect(find.text('Unlocks soon'), findsNWidgets(2));
      expect(find.text('Solar Car'), findsNothing);
    });

    testWidgets('tapping a done project, or the current one, opens it', (
      tester,
    ) async {
      final opened = <String>[];
      await _pump(
        tester,
        ProjectJourney(
          projects: projects,
          studentName: 'Aarav Kumar',
          onOpen: (p) => opened.add(p.unitName),
          onStart: () {},
        ),
      );
      // The map is a scroll box: bring a node into view before the tap.
      for (final name in ['Paper Circuit', 'Robot Hand']) {
        await tester.ensureVisible(find.text(name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
      }
      expect(opened, ['Paper Circuit', 'Robot Hand']);
    });

    testWidgets('a locked project cannot be opened', (tester) async {
      final opened = <String>[];
      await _pump(
        tester,
        ProjectJourney(
          projects: projects,
          studentName: 'Aarav Kumar',
          onOpen: (p) => opened.add(p.unitName),
          onStart: () {},
        ),
      );
      await tester.tap(find.text('Project 3'));
      expect(opened, isEmpty);
    });

    testWidgets('the next project not started: "Up next" and Start Activity', (
      tester,
    ) async {
      var started = 0;
      await _pump(
        tester,
        ProjectJourney(
          projects: [
            _p('Paper Circuit', FeedbackStage.valid),
            _p('Art from Waste', FeedbackStage.notSent),
            _p('Solar Car', FeedbackStage.notSent),
          ],
          studentName: 'Aarav Kumar',
          onOpen: (_) {},
          onStart: () => started++,
        ),
      );
      expect(find.text('Up next'), findsOneWidget);
      await tester.ensureVisible(find.text('Start Activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start Activity'));
      expect(started, 1);
    });

    testWidgets('no projects: a friendly line, no count', (tester) async {
      await _pump(
        tester,
        ProjectJourney(
          projects: const [],
          studentName: 'Aarav Kumar',
          onOpen: (_) {},
          onStart: () {},
        ),
      );
      expect(find.textContaining('No projects yet'), findsOneWidget);
      expect(find.textContaining('done'), findsNothing);
    });
  });

  group('the project page', () {
    testWidgets(
      'feedback given: the chip, the date and what TAP Buddy thinks',
      (tester) async {
        await _pumpPage(
          tester,
          ProjectSheet(
            onClose: () {},

            project: _p(
              'Smart Budget',
              FeedbackStage.valid,
              feedback: 'Your budget adds up.',
              at: DateTime(2026, 9, 5, 18, 10),
            ),
            onSendAgain: () {},
          ),
        );
        expect(find.text('Smart Budget'), findsOneWidget);
        expect(find.text('Feedback given'), findsOneWidget);
        expect(find.textContaining('Shared 5 Sep'), findsOneWidget);
        expect(find.text('What TAP Buddy thinks'), findsOneWidget);
        expect(find.text('Your budget adds up.'), findsOneWidget);
        expect(find.text('Send again'), findsNothing);
      },
    );

    testWidgets('waiting: TAP Buddy is still looking', (tester) async {
      await _pumpPage(
        tester,
        ProjectSheet(
          onClose: () {},

          project: _p('Get Ready', FeedbackStage.waiting),
          onSendAgain: () {},
        ),
      );
      expect(find.text('Waiting for TAP Buddy’s reply'), findsOneWidget);
      expect(
        find.text(
          "I'm still looking at your work. I'll share what I think very soon!",
        ),
        findsOneWidget,
      );
    });

    testWidgets('not valid: the warning and Send again, as often as needed', (
      tester,
    ) async {
      var again = 0;
      await _pumpPage(
        tester,
        ProjectSheet(
          onClose: () {},

          project: _p(
            'Art from Waste',
            FeedbackStage.notValid,
            feedback: 'This photo does not show the activity.',
          ),
          onSendAgain: () => again++,
        ),
      );
      expect(find.text('Wrong submission'), findsOneWidget);
      expect(find.textContaining('do better next time'), findsOneWidget);
      await tester.tap(find.text('Send again'));
      expect(again, 1);
    });
  });

  // Product team (8 Dec): one sheet with everything; no "See my work" step.
  testWidgets('the sheet has the whole project and no second step', (
    tester,
  ) async {
    var closed = 0;
    await _pumpPage(
      tester,
      ProjectSheet(
        project: _p(
          'Get Ready For ScratchJr',
          FeedbackStage.waiting,
          at: DateTime(2026, 9, 5, 18, 10),
        ),
        onSendAgain: () {},
        onClose: () => closed++,
      ),
    );
    expect(find.text('Get Ready For ScratchJr'), findsOneWidget);
    expect(find.text('Waiting for TAP Buddy’s reply'), findsOneWidget);
    expect(find.textContaining('Shared 5 Sep'), findsOneWidget);
    expect(find.text('What TAP Buddy thinks'), findsOneWidget);
    expect(find.text('See my work'), findsNothing);
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(closed, 1);
  });

  // Tracker 18 and the Figma M-ME-01: the points of the project are on the page
  // (not in the sheet). Pending: a coin row under the date. Finished: "· +N
  // points" on the date row.
  group('the points of a project', () {
    Future<void> page(WidgetTester t, FeedbackStage st, {int review = 0}) =>
        _pumpPage(
          t,
          ProjectSheet(
            onClose: () {},

            project: _p('Get Ready', st, at: DateTime(2026, 9, 5, 18, 10)),
            rules: PointRules(reviewValid: review),
            onSendAgain: () {},
          ),
        );

    testWidgets('waiting: a coin row under the date', (tester) async {
      await page(tester, FeedbackStage.waiting);
      expect(find.byKey(const ValueKey('points-coin')), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Points after TAP Buddy’s reply')).dy,
        greaterThan(tester.getTopLeft(find.textContaining('Shared 5 Sep')).dy),
      );
    });

    testWidgets('valid: "+N points" on the date row, from the Worker rule', (
      tester,
    ) async {
      await page(tester, FeedbackStage.valid, review: 15);
      expect(find.text('+15 points'), findsOneWidget);
      expect(find.text('Points after TAP Buddy’s reply'), findsNothing);
      expect(
        tester.getTopLeft(find.text('+15 points')).dy,
        tester.getTopLeft(find.textContaining('Shared 5 Sep')).dy,
      );
    });

    testWidgets('valid but the rule is not known: no points', (tester) async {
      await page(tester, FeedbackStage.valid);
      expect(find.textContaining('points'), findsNothing);
    });

    testWidgets('not valid: +0 points', (tester) async {
      await page(tester, FeedbackStage.notValid, review: 15);
      expect(find.text('+0 points'), findsOneWidget);
    });
  });

  // Figma M-ME-01: the picture is 343 x 180 (radius 12), on #EEEEF1.
  group('the picture sizes', () {
    BoxDecoration photoBox(WidgetTester t) =>
        t
                .widget<Container>(find.byKey(const ValueKey('project-photo')))
                .decoration!
            as BoxDecoration;

    testWidgets('180 high, radius 12', (tester) async {
      await _pumpPage(
        tester,
        ProjectSheet(
          project: _p('Get Ready', FeedbackStage.waiting),
          onSendAgain: () {},
          onClose: () {},
        ),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('project-photo'))).height,
        180,
      );
      expect(photoBox(tester).borderRadius, BorderRadius.circular(12));
      expect(photoBox(tester).color, const Color(0xFFEEEEF1));
    });
  });

  // Figma M-ME-01: the date row has an 18 clock (8 to the text), and a finished
  // project has "· coin +N points" on it. Pending: the points row is 4 below the
  // date and the picture is 16 below the last row.
  group('the date row and the spacing', () {
    Finder icon(String asset) =>
        find.byWidgetPredicate((w) => w is AppIcon && w.asset == asset);

    Future<void> page(WidgetTester t, FeedbackStage st, {int review = 0}) =>
        _pumpPage(
          t,
          ProjectSheet(
            onClose: () {},

            project: _p('Get Ready', st, at: DateTime(2026, 9, 12, 16, 30)),
            rules: PointRules(reviewValid: review),
            onSendAgain: () {},
          ),
        );

    testWidgets('an 18 clock, 8 before the date', (tester) async {
      await page(tester, FeedbackStage.waiting);
      final clock = find.descendant(
        of: find.byType(ProjectSheet),
        matching: icon(AppIcons.clock),
      );
      // The chip has a clock too: the date row's is the 18 one.
      final sizes = [for (final w in tester.widgetList<AppIcon>(clock)) w.size];
      expect(sizes, contains(18));
      final r = tester.getRect(
        find.byWidgetPredicate(
          (w) => w is AppIcon && w.asset == AppIcons.clock && w.size == 18,
        ),
      );
      final date = tester.getTopLeft(find.textContaining('Shared 12 Sep'));
      expect(date.dx - r.right, 8);
    });

    testWidgets('pending: points row 4 below the date, picture 16 below', (
      tester,
    ) async {
      await page(tester, FeedbackStage.waiting);
      final date = tester.getRect(find.textContaining('Shared 12 Sep'));
      final pts = tester.getRect(find.text('Points after TAP Buddy’s reply'));
      expect(pts.top - date.bottom, 4);
      final photo = tester.getRect(find.byKey(const ValueKey('project-photo')));
      expect(photo.top - pts.bottom, 16);
    });

    testWidgets(
      'finished: "· coin +N points" on the date row, picture 16 below',
      (tester) async {
        await page(tester, FeedbackStage.valid, review: 40);
        expect(find.text('·'), findsOneWidget);
        expect(find.byKey(const ValueKey('points-coin')), findsOneWidget);
        final date = tester.getRect(find.textContaining('Shared 12 Sep'));
        final photo = tester.getRect(
          find.byKey(const ValueKey('project-photo')),
        );
        expect(photo.top - date.bottom, 16);
      },
    );

    testWidgets('the chip uses the Figma clock, check and warning icons', (
      tester,
    ) async {
      await page(tester, FeedbackStage.notValid);
      expect(icon(AppIcons.warning), findsWidgets);
      await page(tester, FeedbackStage.valid, review: 40);
      expect(icon(AppIcons.check), findsWidgets);
    });
  });

  // Figma M-ME-01 (wrong format): the caution box with the number of points.
  group('the caution box of work that was not right', () {
    Future<void> notRight(WidgetTester t, {int review = 0}) => _pumpPage(
      t,
      ProjectSheet(
        onClose: () {},

        project: _p('Art', FeedbackStage.notValid),
        rules: PointRules(
          reviewValid: review,
          submissionFirstAttempt: 25, // the first send: not this number
        ),
        onSendAgain: () {},
      ),
    );

    // A valid work earns points_review_valid, from /app/config (product team,
    // 8 Dec: the number comes from the config). The mock says 25: not used.
    testWidgets('says how many points the right work gets', (tester) async {
      await notRight(tester, review: 10);
      expect(
        find.textContaining('You’ll get 10 points only when you send'),
        findsOneWidget,
      );
    });

    testWidgets('the number is not known: the same words, no number', (
      tester,
    ) async {
      await notRight(tester);
      expect(
        find.textContaining('You’ll get points only when'),
        findsOneWidget,
      );
    });

    testWidgets('uses the Figma warning icon, 24', (tester) async {
      await notRight(tester, review: 10);
      final w = tester.widget<AppIcon>(
        find.descendant(
          of: find.byKey(const ValueKey('caution-box')),
          matching: find.byType(AppIcon),
        ),
      );
      expect([w.asset, w.size], [AppIcons.warning, 24]);
    });

    testWidgets('is a #FCEFD6 box, 1 px #9A5B00 line, radius 12, text 14', (
      tester,
    ) async {
      await notRight(tester, review: 10);
      final box =
          tester
                  .widget<Container>(find.byKey(const ValueKey('caution-box')))
                  .decoration!
              as BoxDecoration;
      expect(box.color, const Color(0xFFFCEFD6));
      expect(box.borderRadius, BorderRadius.circular(12));
      expect(box.border, Border.all(color: const Color(0xFF9A5B00)));
      final t = tester.widget<Text>(
        find.textContaining('You’ll get 10 points'),
      );
      expect(
        [t.style!.fontSize, t.style!.color],
        [14, const Color(0xFF9A5B00)],
      );
    });
  });

  // Figma M-ME-01 (project tapped, see my work): the text sizes.
  group('the Figma text sizes', () {
    TextStyle styleOf(WidgetTester t, String text) =>
        t.widget<Text>(find.text(text)).style!;

    testWidgets('title 24 bold, chip 18 medium', (tester) async {
      await _pump(
        tester,
        ProjectSheet(
          project: _p('Get Ready For ScratchJr', FeedbackStage.waiting),
          onSendAgain: () {},
          onClose: () {},
        ),
      );
      final title = styleOf(tester, 'Get Ready For ScratchJr');
      expect([title.fontSize, title.fontWeight], [24, FontWeight.w700]);
      final chip = styleOf(tester, 'Waiting for TAP Buddy’s reply');
      expect([chip.fontSize, chip.fontWeight], [16, FontWeight.w500]);
      expect(
        tester.getSize(find.byKey(const ValueKey('project-chip'))).height,
        32,
      );
    });

    testWidgets('page: title 24, date 14, TAP Buddy thinks 18, text 14', (
      tester,
    ) async {
      await _pumpPage(
        tester,
        ProjectSheet(
          onClose: () {},

          project: _p(
            'Get Ready',
            FeedbackStage.waiting,
            at: DateTime(2026, 9, 12, 16, 30),
          ),
          onSendAgain: () {},
        ),
      );
      expect(styleOf(tester, 'Get Ready').fontSize, 24);
      final date = tester.widget<Text>(find.textContaining('Shared 12 Sep'));
      expect(date.style!.fontSize, 14);
      expect(date.style!.color, const Color(0xFF6E6E7A));
      final points = styleOf(tester, 'Points after TAP Buddy’s reply');
      expect([points.fontSize, points.color], [14, const Color(0xFF6E6E7A)]);
      final thinks = styleOf(tester, 'What TAP Buddy thinks');
      expect([thinks.fontSize, thinks.fontWeight], [18, FontWeight.w600]);
      final body = styleOf(
        tester,
        "I'm still looking at your work. I'll share what I think very soon!",
      );
      expect(body.fontSize, 14);
    });
  });

  // Product bug #7: on a short window the button went below the screen. The
  // content scrolls and "Send again" stays in view.
  testWidgets('a tall sheet scrolls and Send again stays in view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    var again = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            // As in a modal sheet: it may be as high as the window, not more.
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400),
              child: ProjectSheet(
                project: _p(
                  'A project with a long name that takes two lines of the sheet',
                  FeedbackStage.notValid,
                  feedback: 'This project needs another try. ' * 6,
                ),
                onSendAgain: () => again++,
                onClose: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'the sheet overflowed');
    final button = tester.getRect(find.text('Send again'));
    expect(button.bottom, lessThanOrEqualTo(560));
    await tester.tap(find.text('Send again'));
    expect(again, 1);
  });

  // Figma "Project Journey/mobile" (M-ME-01): Heading title, a counter with a big
  // number, Label names, Caption sub labels. Product bug #43.
  group('the Figma text styles', () {
    final projects = [
      _p('Paper Circuit', FeedbackStage.valid),
      _p('Art from Waste', FeedbackStage.notSent),
      _p('Project X', FeedbackStage.notSent),
    ];
    Future<void> pumpPath(WidgetTester tester) => _pump(
      tester,
      ProjectJourney(
        projects: projects,
        studentName: 'Aarav Kumar',
        onOpen: (_) {},
        onStart: () {},
      ),
    );
    TextStyle style(WidgetTester t, String text) =>
        t.widget<Text>(find.text(text)).style!;

    testWidgets('the title is Heading: 18 / 600', (tester) async {
      await pumpPath(tester);
      final s = style(tester, 'Projects this year');
      expect(
        [s.fontSize, s.fontWeight, s.height],
        [18, FontWeight.w600, 24 / 18],
      );
    });

    testWidgets('the counter: a Heading number and a Caption rest, in a pill', (
      tester,
    ) async {
      await pumpPath(tester);
      final counter = find.byKey(const ValueKey('projects-counter'));
      expect(tester.getSize(counter).height, 36);
      final box =
          tester.widget<Container>(counter).decoration! as BoxDecoration;
      expect(box.color, const Color(0xFFE8E8FB));
      final number = tester
          .widget<Text>(find.descendant(of: counter, matching: find.text('1')))
          .style!;
      expect([number.fontSize, number.fontWeight], [18, FontWeight.w600]);
      expect(number.color, const Color(0xFF3E3EA8));
      final rest = style(tester, '/ 3 done');
      expect([rest.fontSize, rest.fontWeight], [12, FontWeight.w400]);
      expect(rest.color, const Color(0xFF3E3EA8));
    });

    testWidgets('names are Label 14 / 500, grey when locked', (tester) async {
      await pumpPath(tester);
      final current = style(tester, 'Art from Waste');
      expect([current.fontSize, current.fontWeight], [14, FontWeight.w500]);
      expect(current.color, const Color(0xFF1C1C21));
      final locked = style(tester, 'Project 3');
      expect([locked.fontSize, locked.fontWeight], [14, FontWeight.w500]);
      expect(locked.color, const Color(0xFF6E6E7A));
    });

    testWidgets('sub labels are Caption 12; "Up next" is accent', (
      tester,
    ) async {
      await pumpPath(tester);
      final next = style(tester, 'Up next');
      expect([next.fontSize, next.fontWeight], [12, FontWeight.w400]);
      expect(next.color, const Color(0xFF3E3EA8));
      final soon = style(tester, 'Unlocks soon');
      expect([soon.fontSize, soon.fontWeight], [12, FontWeight.w400]);
      expect(soon.color, const Color(0xFF6E6E7A));
    });

    testWidgets(
      '"You are here" is Caption 12 and "Start Activity" is Label 14',
      (tester) async {
        await pumpPath(tester);
        final tag = style(tester, 'You are here');
        expect([tag.fontSize, tag.fontWeight], [12, FontWeight.w400]);
        final start = style(tester, 'Start Activity');
        expect([start.fontSize, start.fontWeight], [14, FontWeight.w500]);
        expect(start.color, const Color(0xFF3E3EA8));
      },
    );
  });

  // Figma "Journey map" (M-ME-01): a grey 400 high box that scrolls, the path
  // goes up with the finish trophy at the top, circles 80 (the current one 96
  // with a 124 ring), a zigzag, no connector lines, a flag at the start.
  group('the Figma journey map', () {
    final projects = [
      _p('Done One', FeedbackStage.valid),
      _p('Done Two', FeedbackStage.valid),
      _p('Art from Waste', FeedbackStage.notSent),
      _p('Three', FeedbackStage.notSent),
      _p('Four', FeedbackStage.notSent),
      _p('Five', FeedbackStage.notSent),
    ];
    Future<void> pumpMap(WidgetTester tester) async {
      await _pump(
        tester,
        ProjectJourney(
          projects: projects,
          studentName: 'Aarav Kumar',
          onOpen: (_) {},
          onStart: () {},
          subject: 'coding',
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder circle(String state) => find.byKey(ValueKey('node-circle-$state'));

    // Tracker (Dec 5, journey2.png): a long name ran past the right edge.
    for (final width in [300.0, 325.0, 343.0]) {
      testWidgets('a long project name wraps inside a $width wide map', (
        tester,
      ) async {
        await _pump(
          tester,
          SizedBox(
            width: width,
            child: ProjectJourney(
              projects: [
                _p('Introduction to animation world', FeedbackStage.notSent),
                for (final n in ['B', 'C', 'D', 'E', 'F'])
                  _p(n, FeedbackStage.notSent),
              ],
              studentName: 'Rajesh Sib',
              onOpen: (_) {},
              onStart: () {},
              subject: 'coding',
            ),
          ),
        );
        await tester.pumpAndSettle();
        final map = tester.getRect(find.byKey(const ValueKey('journey-map')));
        final name = tester.getRect(
          find.text('Introduction to animation world'),
        );
        expect(name.left, greaterThanOrEqualTo(map.left));
        expect(name.right, lessThanOrEqualTo(map.right));
        expect(tester.takeException(), isNull);
      });
    }

    // Figma M-ME-01 "Status badge", made 1.5 times bigger by the product team (7
    // Dec, row 6): 45 x 45, a 4.5 px white border, at the bottom right: green with
    // a check when the feedback is given, amber (#FCEFD6) with a clock while it is
    // pending. Its middle is 2 px outside the edge: of the circle, and on the
    // current project of the dotted ring, so the clock peeps out of it.
    group('the status badges', () {
      Future<void> pumpWith(WidgetTester tester, FeedbackStage current) async {
        await _pump(
          tester,
          ProjectJourney(
            projects: [
              _p('Done One', FeedbackStage.valid),
              _p('To Do', current),
              _p('Three', FeedbackStage.notSent),
            ],
            studentName: 'Aarav Kumar',
            onOpen: (_) {},
            onStart: () {},
            subject: 'coding',
          ),
        );
        await tester.pumpAndSettle();
      }

      BoxDecoration deco(WidgetTester t, String key) =>
          t.widget<Container>(find.byKey(ValueKey(key))).decoration!
              as BoxDecoration;

      testWidgets('a project with feedback: a green badge with a check', (
        tester,
      ) async {
        await pumpWith(tester, FeedbackStage.notSent);
        final badge = find.byKey(const ValueKey('node-badge-done'));
        expect(tester.getSize(badge), const Size(45, 45));
        final d = deco(tester, 'node-badge-done');
        expect(d.color, const Color(0xFF2FA866));
        expect(d.shape, BoxShape.circle);
        expect((d.border! as Border).top.color, Colors.white);
        expect((d.border! as Border).top.width, 4.5);
        final icon = tester.widget<AppIcon>(
          find.descendant(of: badge, matching: find.byType(AppIcon)),
        );
        expect([icon.asset, icon.color], [AppIcons.check, Colors.white]);
        expect(icon.size, 21);
        // Its middle is 2 px outside the edge of the 80 circle, at the bottom
        // right (45 degrees): 47.2 across and down.
        final c = tester.getRect(circle('done').first);
        final b = tester.getRect(badge);
        expect(b.left - c.left, closeTo(47.2, 0.5));
        expect(b.top - c.top, closeTo(47.2, 0.5));
      });

      testWidgets('feedback pending: an amber badge with a clock', (
        tester,
      ) async {
        await pumpWith(tester, FeedbackStage.waiting);
        final badge = find.byKey(const ValueKey('node-badge-waiting'));
        expect(tester.getSize(badge), const Size(45, 45));
        expect(
          deco(tester, 'node-badge-waiting').color,
          const Color(0xFFFCEFD6),
        );
        final icon = tester.widget<AppIcon>(
          find.descendant(of: badge, matching: find.byType(AppIcon)),
        );
        expect(
          [icon.asset, icon.color],
          [AppIcons.clock, const Color(0xFF9A5B00)],
        );
        // On the current (96) circle it sits on the dotted ring (124): its middle
        // is 2 px outside the ring, so it peeps out of it.
        final c = tester.getRect(circle('current'));
        final b = tester.getRect(badge);
        expect(b.left - c.left, closeTo(70.8, 0.5));
        expect(b.top - c.top, closeTo(70.8, 0.5));
        final ring = tester.getRect(find.byKey(const ValueKey('node-ring')));
        expect(
          b.right,
          greaterThan(ring.right),
          reason: 'it peeps out of the dotted circle',
        );
      });

      for (final stage in [FeedbackStage.notValid, FeedbackStage.notSent]) {
        testWidgets('$stage: no waiting badge', (tester) async {
          await pumpWith(tester, stage);
          expect(
            find.byKey(const ValueKey('node-badge-waiting')),
            findsNothing,
          );
        });
      }

      // Product team (8 Dec, issue 6): a wrong submission also has an icon, and
      // the label has a colour for each state: amber, red, green.
      testWidgets('wrong submission: a red badge with a warning', (
        tester,
      ) async {
        await pumpWith(tester, FeedbackStage.notValid);
        final badge = find.byKey(const ValueKey('node-badge-wrong'));
        expect(tester.getSize(badge), const Size(45, 45));
        expect(deco(tester, 'node-badge-wrong').color, const Color(0xFFFBE4E4));
        final icon = tester.widget<AppIcon>(
          find.descendant(of: badge, matching: find.byType(AppIcon)),
        );
        expect(
          [icon.asset, icon.color],
          [AppIcons.warning, AppTheme.dangerText],
        );
      });

      Color? labelColor(WidgetTester t, String text) =>
          t.widget<Text>(find.text(text)).style?.color;

      testWidgets('the label is amber while pending', (tester) async {
        await pumpWith(tester, FeedbackStage.waiting);
        expect(
          labelColor(tester, 'Waiting for TAP Buddy’s reply'),
          const Color(0xFFB26A00),
        );
      });

      testWidgets('the label is red for a wrong submission', (tester) async {
        await pumpWith(tester, FeedbackStage.notValid);
        expect(labelColor(tester, 'Wrong submission'), AppTheme.dangerText);
      });

      testWidgets('the label is green when feedback is given', (tester) async {
        await pumpWith(tester, FeedbackStage.notSent);
        expect(labelColor(tester, 'Feedback given'), AppTheme.successGreen);
      });

      testWidgets('a locked project has no badge', (tester) async {
        await pumpWith(tester, FeedbackStage.notSent);
        // One done badge for "Done One" and nothing for the locked "Three".
        expect(find.byKey(const ValueKey('node-badge-done')), findsOneWidget);
      });
    });

    // Tracker (Dec 5, journey.png): on a narrow phone (the WhatsApp browser) the
    // "You are here" tag was cut off at the left edge of the map.
    for (final width in [300.0, 325.0, 343.0]) {
      testWidgets(
        '"You are here" and the avatar fit inside a $width wide map',
        (tester) async {
          await _pump(
            tester,
            SizedBox(
              width: width,
              child: ProjectJourney(
                // The first project is the current one: last in the zigzag.
                projects: [
                  for (final n in ['A', 'B', 'C', 'D', 'E', 'F'])
                    _p(n, FeedbackStage.notSent),
                ],
                studentName: 'Rajesh Sib',
                onOpen: (_) {},
                onStart: () {},
                subject: 'coding',
              ),
            ),
          );
          await tester.pumpAndSettle();
          final map = tester.getRect(find.byKey(const ValueKey('journey-map')));
          final tag = tester.getRect(find.text('You are here'));
          final avatar = tester.getRect(find.text('RS'));
          expect(tag.left, greaterThanOrEqualTo(map.left + 8));
          expect(avatar.left, greaterThanOrEqualTo(map.left + 8));
          // The current project and its ring are inside too, on the right side.
          final ring = tester.getRect(find.byKey(const ValueKey('node-ring')));
          expect(ring.right, lessThanOrEqualTo(map.right));
        },
      );
    }

    // Tracker #5: a project waiting for a rework (the work was not right) or for
    // feedback (PM, pending.png) has a dashed outer circle (Figma "Selected ring": 3 px #5B5BD6, dash 6 gap 4).
    group('the dashed ring of a project to redo', () {
      Future<void> pumpWith(WidgetTester tester, FeedbackStage current) async {
        await _pump(
          tester,
          ProjectJourney(
            projects: [
              _p('Done One', FeedbackStage.valid),
              _p('To Do', current),
              _p('Three', FeedbackStage.notSent),
            ],
            studentName: 'Aarav Kumar',
            onOpen: (_) {},
            onStart: () {},
            subject: 'coding',
          ),
        );
        await tester.pumpAndSettle();
      }

      for (final stage in [FeedbackStage.notValid, FeedbackStage.waiting]) {
        testWidgets('$stage: a dashed circle around the project', (
          tester,
        ) async {
          await pumpWith(tester, stage);
          final ring = tester.widget<DashedCircle>(
            find.byKey(const ValueKey('node-dashed-ring')),
          );
          expect(
            [ring.size, ring.color, ring.strokeWidth, ring.dash, ring.gap],
            [124, const Color(0xFF5B5BD6), 3, 6, 4],
          );
          // It is around the project circle, in the same place as the plain ring.
          expect(
            tester.getCenter(find.byKey(const ValueKey('node-dashed-ring'))),
            tester.getCenter(find.byKey(const ValueKey('node-ring'))),
          );
        });
      }

      for (final stage in [FeedbackStage.notSent, FeedbackStage.valid]) {
        testWidgets('$stage: no dashed circle', (tester) async {
          await pumpWith(tester, stage);
          expect(find.byKey(const ValueKey('node-dashed-ring')), findsNothing);
        });
      }
    });

    testWidgets('a grey box, 400 high, radius 16, that clips and scrolls', (
      tester,
    ) async {
      await pumpMap(tester);
      final map = find.byKey(const ValueKey('journey-map'));
      expect(tester.getSize(map).height, 400);
      final box = tester.widget<Container>(map);
      final d = box.decoration! as BoxDecoration;
      expect(d.color, const Color(0xFFF7F7F8));
      expect(d.borderRadius, BorderRadius.circular(16));
      expect(box.clipBehavior, Clip.antiAlias);
      expect(
        find.descendant(of: map, matching: find.byType(SingleChildScrollView)),
        findsOneWidget,
      );
    });

    // Product team (8 Dec, issue 5): a soft white fade at the top and the bottom
    // of the map, so the middle is in clear focus and there is more to scroll to.
    testWidgets('a white fade at the top and at the bottom', (tester) async {
      await pumpMap(tester);
      final map = tester.getRect(find.byKey(const ValueKey('journey-map')));
      for (final (key, top) in [
        ('journey-fade-top', true),
        ('journey-fade-bottom', false),
      ]) {
        final fade = find.byKey(ValueKey(key));
        expect(fade, findsOneWidget, reason: key);
        final r = tester.getRect(fade);
        expect(r.height, 32);
        expect(top ? r.top : r.bottom, top ? map.top : map.bottom);
        final g =
            (tester.widget<DecoratedBox>(fade).decoration as BoxDecoration)
                    .gradient!
                as LinearGradient;
        // White at the edge of the map, clear towards the middle.
        expect(g.colors.first, Colors.white);
        expect(g.colors.last.a, 0);
        expect(g.begin, top ? Alignment.topCenter : Alignment.bottomCenter);
        expect(
          find.ancestor(of: fade, matching: find.byType(IgnorePointer)),
          findsWidgets,
          reason: 'taps go through to the projects',
        );
      }
    });

    testWidgets('circles: 80 for locked and done, 96 for the current', (
      tester,
    ) async {
      await pumpMap(tester);
      expect(tester.getSize(circle('locked').first), const Size(80, 80));
      expect(tester.getSize(circle('done').first), const Size(80, 80));
      expect(tester.getSize(circle('current')), const Size(96, 96));
      expect(
        tester.getSize(find.byKey(const ValueKey('node-ring'))),
        const Size(124, 124),
      );
    });

    testWidgets('colours and icons follow the Figma', (tester) async {
      await pumpMap(tester);
      Color fill(Finder f) =>
          (tester.widget<Container>(f).decoration! as BoxDecoration).color!;
      expect(fill(circle('locked').first), const Color(0xFFEEEEF1));
      expect(fill(circle('done').first), const Color(0xFF5B5BD6));
      expect(fill(circle('current')), const Color(0xFF5B5BD6));
      expect(
        fill(find.byKey(const ValueKey('node-ring'))),
        const Color(0xFFE8E8FB),
      );
      AppIcon icon(Finder c) => tester.widget<AppIcon>(
        find.descendant(of: c, matching: find.byType(AppIcon)),
      );
      expect(icon(circle('locked').first).asset, AppIcons.lock);
      expect(icon(circle('locked').first).size, 30);
      expect(icon(circle('done').first).asset, AppIcons.coding); // subject
      expect(icon(circle('current')).size, 36);
    });

    testWidgets('the path goes up: locked above the current, done below', (
      tester,
    ) async {
      await pumpMap(tester);
      final locked = tester.getTopLeft(circle('locked').first).dy;
      final current = tester.getTopLeft(circle('current')).dy;
      final done = tester.getTopLeft(circle('done').first).dy;
      expect(locked, lessThan(current));
      expect(current, lessThan(done));
    });

    testWidgets(
      'a zigzag: the nodes are not in one column, and there are no connector lines',
      (tester) async {
        await pumpMap(tester);
        final xs = {
          for (final c in [
            ...circle('locked').evaluate(),
            ...circle('done').evaluate(),
            ...circle('current').evaluate(),
          ])
            tester.getCenter(find.byWidget(c.widget)).dx.round(),
        };
        expect(xs.length, greaterThanOrEqualTo(3));
        expect(find.byKey(const ValueKey('journey-connector')), findsNothing);
      },
    );

    testWidgets(
      'the finish trophy is at the top, the start flag at the bottom',
      (tester) async {
        await pumpMap(tester);
        final finish = find.byKey(const ValueKey('journey-finish'));
        expect(tester.getSize(finish), const Size(64, 64));
        expect(
          (tester.widget<Container>(finish).decoration! as BoxDecoration).color,
          Colors.white,
        );
        expect(
          tester
              .widget<AppIcon>(
                find.descendant(of: finish, matching: find.byType(AppIcon)),
              )
              .asset,
          AppIcons.trophy,
        );
        final top = tester.getTopLeft(finish).dy;
        final first = tester.getTopLeft(circle('locked').first).dy;
        expect(top, lessThan(first));
        final flag = find.textContaining('🚩');
        expect(flag, findsOneWidget);
        expect(
          tester.getTopLeft(flag).dy,
          greaterThan(tester.getTopLeft(circle('done').last).dy),
        );
      },
    );

    testWidgets('the map starts scrolled so the current project is in view', (
      tester,
    ) async {
      await pumpMap(tester);
      final box = tester.getRect(find.byKey(const ValueKey('journey-map')));
      final current = tester.getRect(circle('current'));
      expect(current.top, greaterThanOrEqualTo(box.top));
      expect(current.bottom, lessThanOrEqualTo(box.bottom));
    });
  });
}
