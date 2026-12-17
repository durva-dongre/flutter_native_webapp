import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/shared/widgets/settings_sheet.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// Figma M-ME-04: Settings opens from the bottom over a scrim. It is only the
/// design for now: nothing is saved (no profile API yet).
Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showSettingsSheet(context, name: 'Aarav'),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('has the title, the subtitle and the four sections', (
    tester,
  ) async {
    await _open(tester);
    for (final t in [
      'Settings',
      'Ask a grown-up before changing these',
      'App language',
      'Read messages aloud',
      'Theme',
      'Your account',
      'Pause Account',
      'Delete Account',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.textContaining('Hi Aarav!'), findsOneWidget);
  });

  testWidgets(
    'the title is Title 24/700 and the sheet starts 70 from the top',
    (tester) async {
      await _open(tester);
      final s = tester.widget<Text>(find.text('Settings')).style!;
      expect([s.fontSize, s.fontWeight], [24, FontWeight.w700]);
      final sheet = tester.getRect(
        find.byKey(const ValueKey('settings-sheet')),
      );
      expect(sheet.top, 70);
      expect(sheet.bottom, 812);
    },
  );

  testWidgets('every card is disabled: grey and it ignores taps', (
    tester,
  ) async {
    await _open(tester);
    for (final t in [
      'App language',
      'Read messages aloud',
      'Theme',
      'Your account',
    ]) {
      final card = find.byKey(ValueKey('settings-card-$t'));
      expect(tester.widget<Opacity>(card).opacity, 0.5, reason: t);
      expect(
        find.descendant(of: card, matching: find.byType(IgnorePointer)),
        findsWidgets,
        reason: t,
      );
    }
    Color fill(String label) => tester
        .widget<Container>(
          find
              .ancestor(of: find.text(label), matching: find.byType(Container))
              .first,
        )
        .color!;
    await tester.tap(find.text('हिंदी'), warnIfMissed: false);
    await tester.pump();
    expect(fill('English'), const Color(0xFF5B5BD6)); // still English
  });

  testWidgets('the close button closes the sheet', (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('settings-close')));
    await tester.pumpAndSettle();
    expect(find.text('App language'), findsNothing);
  });
}
