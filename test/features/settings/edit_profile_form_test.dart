import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/settings/presentation/edit_profile_screen.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// Figma M-ME-03: Edit profile. "Save and continue" is on only after a change
/// and hands the form only what changed.
Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onBack,
  String language = 'Hindi',
  String phone = '',
  Future<void> Function(String?, String?)? onSave,
}) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: EditProfileForm(
        firstName: TextEditingController(text: 'Aarav'),
        lastName: TextEditingController(text: 'Kumar'),
        language: language,
        phone: phone,
        onBack: onBack ?? () {},
        onSave: onSave,
      ),
    ),
  );
}

void main() {
  testWidgets('shows the Figma form', (tester) async {
    await _pump(tester);
    for (final t in [
      'Edit profile',
      'Update your details',
      'Your details',
      'First name',
      'Last name',
      'Language',
      'Hindi',
      'Is a brother or sister also using TAP?',
      'Phone number',
      'Confirmed ✓',
      'Save and continue',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.text('AK'), findsOneWidget); // initials, never a photo (R-60)
    expect(find.widgetWithText(TextField, 'Aarav'), findsOneWidget);
  });

  testWidgets('the title is Title 24/700 and the button is 56 high', (
    tester,
  ) async {
    await _pump(tester);
    final s = tester.widget<Text>(find.text('Edit profile')).style!;
    expect([s.fontSize, s.fontWeight], [24, FontWeight.w700]);
    await tester.ensureVisible(find.text('Save and continue'));
    expect(
      tester
          .getSize(
            find.ancestor(
              of: find.text('Save and continue'),
              matching: find.byType(ElevatedButton),
            ),
          )
          .height,
      56,
    );
  });

  ElevatedButton saveButton(WidgetTester tester) =>
      tester.widget<ElevatedButton>(
        find.ancestor(
          of: find.text('Save and continue'),
          matching: find.byType(ElevatedButton),
        ),
      );

  testWidgets('back works, and Save is off until something changes', (
    tester,
  ) async {
    var back = 0;
    await _pump(tester, onBack: () => back++, onSave: (_, _) async {});
    await tester.tap(find.byKey(const ValueKey('edit-back')));
    expect(back, 1);
    await tester.ensureVisible(find.text('Save and continue'));
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('a new language is sent alone; the name is not', (tester) async {
    final sent = <List<String?>>[];
    await _pump(
      tester,
      language: 'en',
      onSave: (n, l) async => sent.add([n, l]),
    );
    await tester.tap(find.byKey(const ValueKey('edit-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    expect(find.text('Hindi'), findsOneWidget);
    await tester.ensureVisible(find.text('Save and continue'));
    await tester.tap(find.text('Save and continue'));
    await tester.pump();
    expect(sent, [
      [null, 'hi'],
    ]);
  });

  testWidgets('the name cannot be changed, only the language', (tester) async {
    await _pump(tester, onSave: (_, _) async {});
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.enabled, isFalse);
    }
  });

  testWidgets('a failed save says so and keeps the form open', (tester) async {
    await _pump(
      tester,
      language: 'en',
      onSave: (_, _) async => throw Exception('RATE_LIMITED'),
    );
    await tester.tap(find.byKey(const ValueKey('edit-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save and continue'));
    await tester.tap(find.text('Save and continue'));
    await tester.pump();
    expect(find.textContaining('could not save'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNotNull); // can try again
  });

  testWidgets('the sibling question cannot be answered yet', (tester) async {
    await _pump(tester);
    await tester.ensureVisible(find.text('Yes'));
    await tester.tap(find.text('Yes'), warnIfMissed: false);
    await tester.pump();
    expect(find.byKey(const ValueKey('sibling-No-on')), findsOneWidget);
    expect(find.byKey(const ValueKey('sibling-Yes-on')), findsNothing);
  });

  testWidgets('the language shows its name, not the code (en -> English)', (
    tester,
  ) async {
    await _pump(tester, language: 'en');
    expect(find.text('English'), findsOneWidget);
    expect(find.text('en'), findsNothing);
  });

  test('language names', () {
    expect(languageName('hi'), 'Hindi');
    expect(languageName('kn'), 'Kannada');
    expect(languageName('mr'), 'Marathi');
    expect(languageName('pa'), 'Punjabi');
    expect(languageName('EN'), 'English');
    expect(languageName('Hindi'), 'Hindi'); // unknown: shown as it is
  });

  test('the phone number shows only the first and last 2 digits (Figma)', () {
    expect(maskPhone('9876543221'), '98XXXXXX21');
    expect(maskPhone('+91 98765 43221'), '91XXXXXXXX21'); // digits only
    expect(maskPhone(''), '••••••••••'); // the Worker sends none: stay hidden
    expect(maskPhone('1234'), '••••'); // too short to show any digit
    expect(maskPhone('98******68'), '98XXXXXX68'); // masked by the Worker
  });

  testWidgets('a phone number is shown masked', (tester) async {
    await _pump(tester, phone: '9876543221');
    expect(find.text('98XXXXXX21'), findsOneWidget);
    expect(find.text('9876543221'), findsNothing);
  });

  testWidgets('a phone number that arrives late keeps the picked language', (
    tester,
  ) async {
    await _pump(tester, language: 'en', onSave: (_, _) async {});
    await tester.tap(find.byKey(const ValueKey('edit-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    await _pump(
      tester,
      language: 'en',
      phone: '98******68',
      onSave: (_, _) async {},
    );
    expect(find.text('98XXXXXX68'), findsOneWidget);
    expect(find.text('Hindi'), findsOneWidget);
  });

  testWidgets('a profile that loads after the form opens is the saved one', (
    tester,
  ) async {
    final first = TextEditingController();
    final last = TextEditingController();
    final saved = <List<String?>>[];
    Widget app(String language) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: EditProfileForm(
        firstName: first,
        lastName: last,
        language: language,
        onBack: () {},
        onSave: (n, l) async => saved.add([n, l]),
      ),
    );
    await tester.pumpWidget(app(''));
    first.text = 'Aarav'; // the screen reads the profile, then rebuilds
    await tester.pumpWidget(app('hi'));
    expect(find.text('Hindi'), findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull, // nothing changed yet
    );
    await tester.tap(find.byKey(const ValueKey('edit-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(saved, [
      [null, 'en'],
    ]);
  });
}
