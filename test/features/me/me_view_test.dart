import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/core/constants/build_info.dart';
import 'package:tapapp/domain/me/level.dart';
import 'package:tapapp/domain/me/my_projects.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';
import 'package:tapapp/features/me/presentation/me_view.dart';
import 'package:tapapp/shared/widgets/app_header.dart' show PostOnboardingBrand;
import 'package:tapapp/shared/widgets/app_icon.dart';

/// R-7: Me has the profile, the level, the points, "Projects this year", the
/// skill chips (placeholders, R-95), settings and switch profile.
const _level = LevelProgress(
  id: 'bronze',
  name: 'Bronze Buddy',
  nextName: 'Silver Buddy',
  label: '120 / 400',
  fraction: 0.3,
  points: 120,
  nextMin: 400,
);

MyProject _p(String name, FeedbackStage stage, {String? feedback}) => MyProject(
  unitName: name,
  assignmentId: 'AS-$name',
  stage: stage,
  feedback: feedback,
);

Future<void> _pump(
  WidgetTester tester, {
  List<MyProject> projects = const [],
  LevelProgress? level = _level,
  int points = 120,
  String? subject = 'science-lab',
  VoidCallback? onStart,
  String? startLabel,
  bool canStartNext = true,
  VoidCallback? onSwitch,
  VoidCallback? onSettings,
  VoidCallback? onEdit,
  bool canSwitch = true,
  void Function(MyProject)? onOpen,
  Size size = const Size(420, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MeView(
          studentName: 'Asha',
          grade: '5',
          school: 'New Horizon Public School',
          points: points,
          subject: subject,
          level: level,
          onStartActivity: onStart ?? () {},
          startLabel: startLabel,
          canStartNext: canStartNext,
          projects: projects,
          onSwitchProfile: onSwitch ?? () {},
          onSettings: onSettings ?? () {},
          onEditProfile: onEdit ?? () {},
          canSwitchProfile: canSwitch,
          onOpenProject: onOpen ?? (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'shows the profile: name, class and school, no photo of the child',
    (tester) async {
      await _pump(tester);
      expect(find.text('Asha'), findsWidgets);
      expect(find.textContaining('Class 5'), findsOneWidget);
      expect(find.textContaining('New Horizon Public School'), findsOneWidget);
      // R-60: the TAP Buddy picture is used, never a photo of the student.
      expect(find.byType(Image), findsWidgets);
    },
  );

  testWidgets('shows the level, its progress and the points', (tester) async {
    await _pump(tester);
    // In the profile card ("My level") and in the level card.
    expect(find.text('Bronze Buddy'), findsNWidgets(2));
    expect(find.text('120 of 400 points'), findsOneWidget);
    expect(find.textContaining('Silver Buddy'), findsWidgets);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('120'), findsWidgets);
  });

  testWidgets('no level (the Worker was not reached): the points still show', (
    tester,
  ) async {
    await _pump(tester, level: null);
    expect(find.text('Bronze Buddy'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('120'), findsWidgets);
  });

  testWidgets('has the placeholder skill chips (R-95, design M-ME-01)', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text("You’re getting better at"), findsOneWidget);
    expect(find.textContaining('Making new things'), findsOneWidget);
    expect(find.textContaining('Being on time'), findsOneWidget);
  });

  testWidgets(
    'with projects: the count, the one done and the one in progress',
    (tester) async {
      await _pump(
        tester,
        projects: [
          _p('Glowing LED Card', FeedbackStage.valid),
          _p('Paper Circuit', FeedbackStage.waiting),
          _p('Robot Hand', FeedbackStage.notSent),
          _p('Solar Car', FeedbackStage.notSent),
        ],
      );
      expect(find.text('Projects this year'), findsOneWidget);
      expect(find.text('/ 4 done'), findsOneWidget); // the counter's small part
      expect(find.text('Glowing LED Card'), findsOneWidget);
      expect(find.text('Feedback given'), findsOneWidget);
      expect(find.text('Paper Circuit'), findsOneWidget);
      expect(find.text('Waiting for TAP Buddy’s reply'), findsOneWidget);
      // The next ones are locked: no names yet (design M-ME-01).
      expect(find.text('Robot Hand'), findsNothing);
      expect(find.text('Project 3'), findsOneWidget);
    },
  );

  testWidgets('without projects: a friendly empty state', (tester) async {
    await _pump(tester);
    expect(find.text('Projects this year'), findsOneWidget);
    expect(find.textContaining('No projects yet'), findsOneWidget);
    expect(find.textContaining('done'), findsNothing);
  });

  testWidgets('tapping a project opens it', (tester) async {
    MyProject? opened;
    await _pump(
      tester,
      projects: [_p('Glowing LED Card', FeedbackStage.valid)],
      onOpen: (p) => opened = p,
    );
    await tester.ensureVisible(find.text('Glowing LED Card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Glowing LED Card'));
    expect(opened?.unitName, 'Glowing LED Card');
  });

  testWidgets('has the switch profile strip and a settings button', (
    tester,
  ) async {
    var switched = 0;
    var settings = 0;
    await _pump(
      tester,
      onSwitch: () => switched++,
      onSettings: () => settings++,
    );

    expect(find.textContaining('Not Asha?'), findsOneWidget);
    await tester.tap(find.text('Switch profile'));
    expect(switched, 1);

    await tester.tap(find.byTooltip('Settings'));
    expect(settings, 1);
  });

  testWidgets('has no Sign out and no theme switch on the page itself', (
    tester,
  ) async {
    await _pump(tester);
    for (final word in ['Sign out', 'Log out', 'Theme', 'Dark']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
  });

  // Until the designer sends art for the other levels, every level shows the
  // Bronze pictures.
  testWidgets('a Silver student also sees the TAP Buddy pictures', (
    tester,
  ) async {
    await _pump(
      tester,
      points: 1200,
      level: const LevelProgress(
        id: 'silver',
        name: 'Silver Buddy',
        nextName: 'Gold Buddy',
        label: '1200 / 5000',
        fraction: 0.05,
        points: 1200,
        nextMin: 5000,
      ),
    );
    final assets = tester
        .widgetList<Image>(find.byType(Image))
        .map((i) => (i.image as AssetImage).assetName)
        .toList();
    expect(assets, contains('assets/profile-screen/bronze-buddy.png'));
    expect(assets, contains('assets/profile-screen/bronze-thumb.png'));
  });

  // Design M-ME-01 and M-ME-02.
  group('the design', () {
    testWidgets('the welcome line and the settings button', (tester) async {
      await _pump(tester);
      expect(find.text('Welcome, Asha 👋'), findsOneWidget);
      expect(find.text('Here’s how you’re doing this year'), findsOneWidget);
      expect(find.byTooltip('Settings'), findsOneWidget);
    });

    testWidgets('a new student: "Let\'s start your TAP journey"', (
      tester,
    ) async {
      await _pump(
        tester,
        points: 0,
        level: const LevelProgress(
          id: 'bronze',
          name: 'Bronze Buddy',
          nextName: 'Silver Buddy',
          label: '0 / 400',
          fraction: 0,
          points: 0,
          nextMin: 400,
        ),
      );
      expect(find.text("Let's start your TAP journey"), findsOneWidget);
      expect(
        find.text('Skills you get good at will show up here'),
        findsOneWidget,
      );
      expect(find.text('0 of 400 points'), findsOneWidget);
      expect(
        find.text('Finish your first activity to start earning points'),
        findsOneWidget,
      );
    });

    testWidgets('the profile card: initials, class, subject and school', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('A'), findsWidgets);
      expect(find.textContaining('Class 5'), findsOneWidget);
      expect(find.text('Science'), findsOneWidget); // science-lab, friendly
      expect(find.text('Level'), findsOneWidget);
    });

    testWidgets('the level card: points left and Start Activity', (
      tester,
    ) async {
      var started = 0;
      await _pump(tester, onStart: () => started++);
      expect(find.text('Your level'), findsOneWidget);
      expect(
        find.text('You need 280 more points for Silver Buddy'),
        findsOneWidget,
      );
      await tester.tap(find.text('Start Activity'));
      expect(started, 1);
    });

    testWidgets('the points card: the total and what points are', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('Total points earned'), findsOneWidget);
      expect(find.text('What are points?'), findsOneWidget);
      expect(
        find.text('Earn points by completing TAP Activities every week!'),
        findsOneWidget,
      );
    });
  });

  group('Figma M-ME-01 (product bug #40)', () {
    TextStyle style(WidgetTester t, Finder f) => t.widget<Text>(f).style!;
    void expectStyle(TextStyle s, double size, int weight, [double? line]) {
      expect(s.fontSize, size);
      expect(s.fontWeight!.value, weight);
      if (line != null) expect(s.height, line / size);
    }

    testWidgets('no "TAP" mark; the build line opens from the logos', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('TAP'), findsNothing);
      await tester.longPress(find.byType(PostOnboardingBrand));
      await tester.pump();
      expect(find.text(BuildInfo.label), findsOneWidget);
    });

    testWidgets('the welcome line is Title, the subtitle is Body', (
      tester,
    ) async {
      await _pump(tester);
      expectStyle(
        style(tester, find.textContaining('Welcome, Asha')),
        24,
        700,
        32,
      );
      expectStyle(
        style(tester, find.text('Here’s how you’re doing this year')),
        14,
        400,
        20,
      );
    });

    testWidgets('the level card: Caption, Heading, Label, Caption', (
      tester,
    ) async {
      await _pump(tester);
      expectStyle(style(tester, find.text('Your level')), 12, 400, 16);
      expectStyle(style(tester, find.text('Bronze Buddy').last), 18, 600, 24);
      expectStyle(style(tester, find.text('120 of 400 points')), 14, 500, 18);
      expectStyle(
        style(tester, find.textContaining('more points for')),
        12,
        400,
        16,
      );
    });

    testWidgets('the points card: Caption and a Title number', (tester) async {
      await _pump(tester);
      expectStyle(style(tester, find.text('Total points earned')), 12, 400, 16);
      expectStyle(style(tester, find.text('120').first), 24, 700, 32);
    });

    testWidgets('the profile card: level name is Label in the accent colour', (
      tester,
    ) async {
      await _pump(tester);
      final s = style(tester, find.text('Bronze Buddy').first);
      expectStyle(s, 14, 500, 18);
      expect(s.color, const Color(0xFF3E3EA8));
    });

    testWidgets('the three cards have radius 20', (tester) async {
      await _pump(tester);
      final cards = tester
          .widgetList<Container>(find.byType(Container))
          .where(
            (c) =>
                c.decoration is BoxDecoration &&
                (c.decoration! as BoxDecoration).borderRadius ==
                    BorderRadius.circular(20),
          );
      expect(cards.length, greaterThanOrEqualTo(3));
    });
  });

  testWidgets('the profile card has the Figma "Edit profile" button', (
    tester,
  ) async {
    var tapped = 0;
    await _pump(tester, onEdit: () => tapped++);
    final button = find.byKey(const ValueKey('edit-profile-button'));
    expect(tester.getSize(button).height, 56);
    await tester.tap(button);
    expect(tapped, 1);
    expect(find.text('Edit profile'), findsOneWidget);
  });

  // The journey map scrolls to the current project. That must not scroll the
  // whole Me page: Me opens at the top.
  testWidgets('Me opens at the top, not at the journey', (tester) async {
    await _pump(
      tester,
      size: const Size(375, 700),
      projects: [
        _p('A', FeedbackStage.valid),
        _p('B', FeedbackStage.valid),
        _p('C', FeedbackStage.notSent),
        _p('D', FeedbackStage.notSent),
        _p('E', FeedbackStage.notSent),
        _p('F', FeedbackStage.notSent),
      ],
    );
    await tester.pumpAndSettle();
    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(page.position.pixels, 0);
  });

  testWidgets('the profile card shows the icon of the subject', (tester) async {
    await _pump(tester, subject: 'financial-literacy');
    expect(find.text('Financial Literacy'), findsOneWidget);
    expect(
      tester.widgetList<AppIcon>(find.byType(AppIcon)).map((i) => i.asset),
      contains(AppIcons.finLit),
    );
  });

  // Product bug #10: "Not Shivansh? Switch to your profile" is only useful with 2 or
  // more profiles on the phone. With one there is nobody to switch to.
  testWidgets(
    'the switch profile bar is shown only when there is someone to switch to',
    (tester) async {
      await _pump(tester, canSwitch: true);
      expect(find.text('Switch profile'), findsOneWidget);
      await _pump(tester, canSwitch: false);
      expect(find.text('Switch profile'), findsNothing);
      expect(find.textContaining('Not Asha'), findsNothing);
    },
  );

  // Product team (7 Dec, row 4): the card button and the bubble above the current
  // project follow the milestone, not always "Start Activity".
  group('the start button follows the milestone', () {
    for (final label in ['Send your work', 'Start Quiz']) {
      testWidgets('$label: in the level card and above the project', (
        tester,
      ) async {
        await _pump(
          tester,
          startLabel: label,
          projects: [_p('One', FeedbackStage.notSent)],
        );
        expect(find.text(label), findsNWidgets(2));
        expect(find.text('Start Activity'), findsNothing);
      });
    }

    // The feedback of the activity before is not seen yet (R-68): the next project
    // cannot be started. No bubble, and a tap opens its sheet, not the activity.
    testWidgets('next project cannot be started yet: no bubble, no start', (
      tester,
    ) async {
      var started = 0;
      MyProject? opened;
      await _pump(
        tester,
        startLabel: 'Check Feedback',
        canStartNext: false,
        onStart: () => started++,
        onOpen: (p) => opened = p,
        projects: [
          _p('Done One', FeedbackStage.valid),
          _p('Next Two', FeedbackStage.notSent),
        ],
      );
      expect(find.text('Check Feedback'), findsOneWidget, reason: 'the card');
      expect(find.text('Start Activity'), findsNothing, reason: 'no bubble');
      expect(find.text('Up next'), findsOneWidget);
      await tester.tap(find.text('Next Two'));
      await tester.pump();
      expect(started, 0);
      expect(opened?.unitName, 'Next Two');
    });

    testWidgets('no label given: Start Activity', (tester) async {
      await _pump(tester, projects: [_p('One', FeedbackStage.notSent)]);
      expect(find.text('Start Activity'), findsNWidgets(2));
    });

    testWidgets('Reshare Submission: in the level card', (tester) async {
      await _pump(
        tester,
        startLabel: 'Reshare Submission',
        projects: [_p('One', FeedbackStage.notValid)],
      );
      expect(find.text('Reshare Submission'), findsOneWidget);
    });
  });
}
