import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/activity_step.dart';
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
}
