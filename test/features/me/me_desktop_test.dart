import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/me/level.dart';
import 'package:tapapp/domain/me/my_projects.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';
import 'package:tapapp/features/me/presentation/me_view.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// Figma desktop Me (1440): ME-01 project journey 2189:12901, ME-02 new student
/// 2189:12210.
const _level = LevelProgress(
  id: 'bronze',
  name: 'Bronze Buddy',
  nextName: 'Silver Buddy',
  label: '120 / 400',
  fraction: 0.3,
  points: 120,
  nextMin: 400,
);

MyProject _p(String name, FeedbackStage stage) =>
    MyProject(unitName: name, assignmentId: 'AS-$name', stage: stage);

Future<void> _pump(
  WidgetTester t, {
  int points = 120,
  List<MyProject>? projects,
}) async {
  t.view.physicalSize = const Size(1440, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MeView(
          studentName: 'Aarav Kumar',
          grade: '4',
          school: 'Sarvodaya Co-ed Vidyalaya, Rohini',
          points: points,
          subject: 'science-lab',
          level: _level,
          projects:
              projects ??
              [
                _p('Smart Budget', FeedbackStage.valid),
                _p('Paper Bridge', FeedbackStage.valid),
                _p('Art from Waste', FeedbackStage.notSent),
                _p('Tinker Toys', FeedbackStage.notSent),
              ],
          onStartActivity: () {},
          onSwitchProfile: () {},
          onSettings: () {},
          onEditProfile: () {},
          onOpenProject: (_) {},
        ),
      ),
    ),
  );
  await t.pump();
}

void _font(WidgetTester t, Finder f, double size, double line, FontWeight w) {
  final style = t.widget<Text>(f.first).style!;
  expect(style.fontSize, size);
  expect(style.height! * style.fontSize!, closeTo(line, 0.01));
  expect(style.fontWeight, w);
}

void main() {
  testWidgets('the Start Activity bubble is as wide as its label', (t) async {
    await _pump(t);
    final bubble = find.ancestor(
      of: find.text('Start Activity'),
      matching: find.byType(Container),
    );
    // The path comes before the level card, so the bubble is found by its height.
    final widths = [
      for (final e in bubble.evaluate())
        if (e.size!.height == 48) e.size!.width,
    ];
    expect(widths, isNotEmpty);
    expect(widths.first, lessThan(250));
  });

  testWidgets('the layout: 1200 card, 754 + 350 columns, 32 apart', (t) async {
    await _pump(t);
    expect(
      t.getSize(find.byKey(const ValueKey('me-wide-content'))).width,
      1200,
    );
    expect(t.getSize(find.byKey(const ValueKey('me-level-card'))).width, 754);
    expect(t.getSize(find.byKey(const ValueKey('me-points-card'))).width, 754);
    expect(t.getSize(find.byKey(const ValueKey('me-journey-card'))).width, 754);
    final profile = find.byKey(const ValueKey('me-profile-card'));
    expect(t.getSize(profile).width, 350);
    final gap =
        t.getTopLeft(profile).dx -
        t.getTopRight(find.byKey(const ValueKey('me-level-card'))).dx;
    expect(gap, 32);
    // The cards are 32 apart, one under the other.
    expect(
      t.getTopLeft(find.byKey(const ValueKey('me-points-card'))).dy -
          t.getBottomLeft(find.byKey(const ValueKey('me-level-card'))).dy,
      32,
    );
  });

  testWidgets('sizes: switch bar button 64, bar 12, edit 80, map 560', (
    t,
  ) async {
    await _pump(t);
    expect(
      t.getSize(find.widgetWithText(FilledButton, 'Switch profile')).height,
      64,
    );
    expect(t.getSize(find.byKey(const ValueKey('me-level-bar'))).height, 12);
    expect(
      t.getSize(find.byKey(const ValueKey('edit-profile-button'))).height,
      80,
    );
    expect(t.getSize(find.byKey(const ValueKey('journey-map'))).height, 560);
    expect(t.getSize(find.byTooltip('Settings')), const Size(48, 48));
  });

  testWidgets('fonts follow the desktop styles', (t) async {
    await _pump(t);
    _font(t, find.text('Welcome, Aarav 👋'), 28, 36, FontWeight.w700);
    _font(
      t,
      find.text('Here’s how you’re doing this year'),
      18,
      27,
      FontWeight.w400,
    );
    _font(t, find.text('Bronze Buddy'), 22, 32, FontWeight.w600);
    _font(t, find.text('Your level'), 14, 20, FontWeight.w400);
    _font(t, find.text('120 of 400 points'), 18, 24, FontWeight.w500);
    _font(t, find.text('Total points earned'), 14, 20, FontWeight.w400);
    _font(t, find.text('120'), 28, 36, FontWeight.w700);
    _font(t, find.text('What are points?'), 18, 24, FontWeight.w500);
    _font(t, find.text('Edit profile'), 18, 24, FontWeight.w500);
    _font(t, find.text('Aarav Kumar'), 22, 32, FontWeight.w600);
    _font(t, find.text('Projects this year'), 22, 32, FontWeight.w600);
    _font(t, find.text('Unlocks soon'), 14, 20, FontWeight.w400);
  });

  testWidgets('a new student: 0 points shows the start line', (t) async {
    await _pump(
      t,
      points: 0,
      projects: [_p('Paper Bridge', FeedbackStage.notSent)],
    );
    expect(find.text('Let\'s start your TAP journey'), findsOneWidget);
    expect(
      find.text('Finish your first activity to start earning points'),
      findsOneWidget,
    );
    expect(
      find.text('Skills you get good at will show up here'),
      findsOneWidget,
    );
  });
}
