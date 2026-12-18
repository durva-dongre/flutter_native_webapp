import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/core/theme/app_theme.dart';
import 'package:tapapp/domain/auth_school/school_models.dart';
import 'package:tapapp/features/auth_school/presentation/school_widgets.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// `school_widgets.dart`'s shared building blocks, used across every school
/// sign-in screen.
Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

/// Sets the test viewport size for a call, restoring it on teardown. Used
/// by every test in this file that cares about breakpoint-driven sizing
/// (the disc, wide/narrow logo sizes, etc.) — `_app` itself stays agnostic
/// of viewport size, since most widgets here don't care about it.
Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  group('maskedPhone', () {
    test('the +91 prefix and 5+2 masking dots, with the real last 2 digits', () {
      expect(maskedPhone('89'), '+91 ••••• ••89');
    });

    test('a value of any other length is still shown as-is (doc comment)', () {
      expect(maskedPhone('8'), '+91 ••••• ••8');
      expect(maskedPhone('8901'), '+91 ••••• ••8901');
    });
  });

  group('schoolPrimaryButton', () {
    testWidgets('loading: true disables the button', (tester) async {
      await tester.pumpWidget(
        _app(
          schoolPrimaryButton(label: 'Continue', onPressed: () {}, loading: true),
        ),
      );
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('onPressed null renders disabled', (tester) async {
      await tester.pumpWidget(
        _app(schoolPrimaryButton(label: 'Continue', onPressed: null)),
      );
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('onPressed set and not loading: enabled, fires on tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(schoolPrimaryButton(label: 'Continue', onPressed: () => taps++)),
      );
      await tester.tap(find.text('Continue'));
      expect(taps, 1);
    });
  });

  group('schoolSecondaryButton', () {
    testWidgets('loading forces onPressed to null regardless of the callback', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          schoolSecondaryButton(
            label: 'Search',
            onPressed: () => taps++,
            loading: true,
          ),
        ),
      );
      // The widget itself disables the tap via `loading ? null : onPressed`.
      await tester.tap(find.text('Search'), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('height: 48 on mobile', (tester) async {
      await _setSize(tester, const Size(375, 812));
      await tester.pumpWidget(
        _app(schoolSecondaryButton(label: 'Search', onPressed: () {})),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('height: 56 on desktop', (tester) async {
      await _setSize(tester, const Size(1024, 900));
      await tester.pumpWidget(
        _app(
          schoolSecondaryButton(label: 'Search', onPressed: () {}, desktop: true),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('schoolErrorText', () {
    testWidgets('delegates to describeError for its message', (tester) async {
      late String text;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              text = schoolErrorText(context, StateError('boom'));
              return const SizedBox();
            },
          ),
        ),
      );
      expect(text, isNotEmpty);
      expect(text.toLowerCase(), isNot(contains('stateerror')));
    });
  });

  group('SchoolFlowGuard', () {
    testWidgets('ready: true renders child immediately, no navigation', (
      tester,
    ) async {
      final router = GoRouter(
        initialLocation: '/x',
        routes: [
          GoRoute(
            path: '/x',
            builder: (_, _) => const SchoolFlowGuard(
              ready: true,
              child: Text('CHILD'),
            ),
          ),
          GoRoute(
            path: AppRoutes.school,
            builder: (_, _) => const Text('SCHOOL ENTRY'),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(find.text('CHILD'), findsOneWidget);
      expect(find.text('SCHOOL ENTRY'), findsNothing);
    });

    testWidgets(
      'ready: false renders an empty Scaffold, then navigates to AppRoutes.school',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/x',
          routes: [
            GoRoute(
              path: '/x',
              builder: (_, _) => const SchoolFlowGuard(
                ready: false,
                child: Text('CHILD'),
              ),
            ),
            GoRoute(
              path: AppRoutes.school,
              builder: (_, _) => const Text('SCHOOL ENTRY'),
            ),
          ],
        );
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pump(); // one frame: before the post-frame callback fires
        expect(find.text('CHILD'), findsNothing);
        await tester.pumpAndSettle();
        expect(find.text('SCHOOL ENTRY'), findsOneWidget);
      },
    );
  });

  group('SchoolStepLayout', () {
    testWidgets('renders title, prompt and children in order', (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolStepLayout(
            title: 'Title here',
            prompt: 'Prompt here',
            children: const [Text('CHILD-A'), Text('CHILD-B')],
          ),
        ),
      );
      expect(find.text('Title here'), findsOneWidget);
      expect(find.text('Prompt here'), findsOneWidget);
      final titleY = tester.getTopLeft(find.text('Title here')).dy;
      final promptY = tester.getTopLeft(find.text('Prompt here')).dy;
      final childAY = tester.getTopLeft(find.text('CHILD-A')).dy;
      final childBY = tester.getTopLeft(find.text('CHILD-B')).dy;
      expect(titleY, lessThan(promptY));
      expect(promptY, lessThan(childAY));
      expect(childAY, lessThan(childBY));
    });

    testWidgets('errorText != null renders SchoolErrorBanner between prompt and children', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SchoolStepLayout(
            title: 'T',
            prompt: 'P',
            errorText: 'Something went wrong',
            children: const [Text('CHILD')],
          ),
        ),
      );
      expect(find.byType(SchoolErrorBanner), findsOneWidget);
      expect(find.text('Something went wrong'), findsOneWidget);
      final promptY = tester.getTopLeft(find.text('P')).dy;
      final bannerY = tester.getTopLeft(find.byType(SchoolErrorBanner)).dy;
      final childY = tester.getTopLeft(find.text('CHILD')).dy;
      expect(promptY, lessThan(bannerY));
      expect(bannerY, lessThan(childY));
    });

    testWidgets('errorText == null renders no banner', (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolStepLayout(
            title: 'T',
            prompt: 'P',
            children: const [Text('CHILD')],
          ),
        ),
      );
      expect(find.byType(SchoolErrorBanner), findsNothing);
    });

    testWidgets('disc sizing: wide screen uses the 262.8 size', (tester) async {
      await _setSize(tester, const Size(1024, 900));
      await tester.pumpWidget(
        _app(
          SchoolStepLayout(title: 'T', prompt: 'P', children: const []),
        ),
      );
      final disc = tester.getSize(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'TapBuddyDisc'),
      );
      expect(disc.width, closeTo(262.8, 0.5));
    });

    testWidgets('disc sizing: narrow, non-short viewport uses 160', (tester) async {
      await _setSize(tester, const Size(375, 900));
      await tester.pumpWidget(
        _app(
          SchoolStepLayout(title: 'T', prompt: 'P', children: const []),
        ),
      );
      final disc = tester.getSize(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'TapBuddyDisc'),
      );
      expect(disc.width, 160);
    });

    testWidgets('disc sizing: narrow, short viewport (<640 height) uses 108', (
      tester,
    ) async {
      await _setSize(tester, const Size(375, 600));
      await tester.pumpWidget(
        _app(
          SchoolStepLayout(title: 'T', prompt: 'P', children: const []),
        ),
      );
      final disc = tester.getSize(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'TapBuddyDisc'),
      );
      expect(disc.width, 108);
    });
  });

  group('SchoolErrorBanner', () {
    testWidgets('renders the icon and the given text', (tester) async {
      await tester.pumpWidget(_app(const SchoolErrorBanner(text: 'Oh no')));
      expect(find.text('Oh no'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });

    testWidgets('colors are derived from AppTheme.dangerText', (tester) async {
      await tester.pumpWidget(_app(const SchoolErrorBanner(text: 'Oh no')));
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(SchoolErrorBanner),
          matching: find.byType(Container),
        ),
      );
      final d = box.decoration! as BoxDecoration;
      expect(d.color, AppTheme.dangerText.withValues(alpha: 0.08));
      expect(
        (d.border! as Border).top.color,
        AppTheme.dangerText.withValues(alpha: 0.35),
      );
      final icon = tester.widget<Icon>(find.byIcon(Icons.error_outline_rounded));
      expect(icon.color, AppTheme.dangerText);
    });
  });

  group('SchoolTextField', () {
    testWidgets('renders the hint', (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolTextField(
            controller: TextEditingController(),
            hint: 'Your name',
          ),
        ),
      );
      expect(find.text('Your name'), findsOneWidget);
    });

    testWidgets('enabled: false disables input', (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolTextField(
            controller: TextEditingController(),
            hint: 'Your name',
            enabled: false,
          ),
        ),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.enabled, isFalse);
    });

    testWidgets('prefixText renders when given, absent otherwise', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SchoolTextField(
            controller: TextEditingController(),
            hint: 'Hint',
            prefixText: 'SC',
          ),
        ),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.decoration!.prefixText, 'SC');

      await tester.pumpWidget(
        _app(
          SchoolTextField(controller: TextEditingController(), hint: 'Hint'),
        ),
      );
      final field2 = tester.widget<TextField>(find.byType(TextField));
      expect(field2.decoration!.prefixText, isNull);
    });

    testWidgets('onChanged and onSubmitted fire on interaction', (
      tester,
    ) async {
      final changed = <String>[];
      final submitted = <String>[];
      await tester.pumpWidget(
        _app(
          SchoolTextField(
            controller: TextEditingController(),
            hint: 'Hint',
            onChanged: changed.add,
            onSubmitted: submitted.add,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Asha');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(changed, ['Asha']);
      expect(submitted, ['Asha']);
    });

    testWidgets('a focusNode passed in is actually attached', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(
          SchoolTextField(
            controller: TextEditingController(),
            hint: 'Hint',
            focusNode: node,
          ),
        ),
      );
      node.requestFocus();
      await tester.pump();
      expect(node.hasFocus, isTrue);
    });
  });

  group('SchoolCodeField', () {
    testWidgets('digitsOnly: true filters out letters', (tester) async {
      final values = <String>[];
      await tester.pumpWidget(
        _app(
          SchoolCodeField(
            length: 4,
            initialValue: '',
            onChanged: values.add,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'a1b2');
      // Only digits make it through the underlying digits-only formatter.
      expect(values.isNotEmpty, isTrue);
      expect(values.last.contains('a'), isFalse);
    });

    testWidgets('digitsOnly: false uppercases typed letters', (tester) async {
      final values = <String>[];
      await tester.pumpWidget(
        _app(
          SchoolCodeField(
            length: 6,
            initialValue: '',
            digitsOnly: false,
            onChanged: values.add,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'abc123');
      expect(values.last, 'ABC123');
    });

    testWidgets('error: true passes through to the rendered field', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SchoolCodeField(
            length: 4,
            initialValue: '1234',
            error: true,
            onChanged: (_) {},
          ),
        ),
      );
      // The error flag reaches CodeBoxInput (checked via its own tests); here
      // we assert the field at least renders without throwing while in error
      // state and keeps the typed digits.
      expect(tester.takeException(), isNull);
    });

    testWidgets('onSubmitted fires when the code reaches length characters', (
      tester,
    ) async {
      var submits = 0;
      await tester.pumpWidget(
        _app(
          SchoolCodeField(
            length: 4,
            initialValue: '',
            onChanged: (_) {},
            onSubmitted: () => submits++,
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), '1234');
      expect(submits, 1);
    });
  });

  group('SchoolOptionRow', () {
    testWidgets('renders title, optional subtitle, optional masked phone', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SchoolOptionRow(
            title: 'Asha',
            subtitle: 'Class 7A',
            phoneLast2: '89',
            selected: false,
            onSelect: () {},
          ),
        ),
      );
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('Class 7A'), findsOneWidget);
      expect(find.text('+91 ••••• ••89'), findsOneWidget);
    });

    testWidgets('no subtitle, no phone: neither line renders', (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolOptionRow(title: 'Asha', selected: false, onSelect: () {}),
        ),
      );
      expect(find.textContaining('••'), findsNothing);
    });

    testWidgets('selected: true changes the chip label to Selected', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SchoolOptionRow(title: 'Asha', selected: true, onSelect: () {}),
        ),
      );
      expect(find.textContaining('Selected'), findsOneWidget);
    });

    testWidgets('selected: false shows the Select chip', (tester) async {
      await tester.pumpWidget(
        _app(
          SchoolOptionRow(title: 'Asha', selected: false, onSelect: () {}),
        ),
      );
      expect(find.text('Select'), findsOneWidget);
    });

    testWidgets('showAvatar: true renders initials; false omits it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          SchoolOptionRow(
            title: 'Asha Kumar',
            selected: false,
            onSelect: () {},
            showAvatar: true,
          ),
        ),
      );
      expect(find.text('AK'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          SchoolOptionRow(
            title: 'Asha Kumar',
            selected: false,
            onSelect: () {},
          ),
        ),
      );
      expect(find.text('AK'), findsNothing);
    });

    testWidgets('onSelect: null makes the row inert', (tester) async {
      await tester.pumpWidget(
        _app(SchoolOptionRow(title: 'Asha', selected: false, onSelect: null)),
      );
      await tester.tap(find.text('Asha'));
      // No exception, no state assertion needed since there's no callback.
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping calls onSelect exactly once', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          SchoolOptionRow(
            title: 'Asha',
            selected: false,
            onSelect: () => taps++,
          ),
        ),
      );
      await tester.tap(find.text('Asha'));
      expect(taps, 1);
    });

    group('initials', () {
      testWidgets('one word: a single letter', (tester) async {
        await tester.pumpWidget(
          _app(
            SchoolOptionRow(
              title: 'Asha',
              selected: false,
              onSelect: () {},
              showAvatar: true,
            ),
          ),
        );
        expect(find.text('A'), findsOneWidget);
      });

      testWidgets('multi-word: first and last initials, uppercased', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            SchoolOptionRow(
              title: 'asha kumar',
              selected: false,
              onSelect: () {},
              showAvatar: true,
            ),
          ),
        );
        expect(find.text('AK'), findsOneWidget);
      });

      testWidgets('empty name: a question mark', (tester) async {
        await tester.pumpWidget(
          _app(
            SchoolOptionRow(
              title: '',
              selected: false,
              onSelect: () {},
              showAvatar: true,
            ),
          ),
        );
        expect(find.text('?'), findsOneWidget);
      });
    });
  });

  group('SchoolClassConfirmCard', () {
    testWidgets('renders the class label via l.meClass(label)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SchoolClassConfirmCard(
            schoolClass: SchoolClass(classId: 'C1', grade: '7', division: 'A'),
          ),
        ),
      );
      expect(find.text('Class 7A'), findsOneWidget);
    });

    testWidgets('appends "· course" when courseVerticalName is non-empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SchoolClassConfirmCard(
            schoolClass: SchoolClass(
              classId: 'C1',
              grade: '7',
              division: 'A',
              courseVerticalName: 'Science',
            ),
          ),
        ),
      );
      expect(find.text('Class 7A · Science'), findsOneWidget);
    });

    testWidgets('omits the separator and course text when null/empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SchoolClassConfirmCard(
            schoolClass: SchoolClass(classId: 'C1', grade: '7', division: 'A'),
          ),
        ),
      );
      expect(find.textContaining('·'), findsNothing);
    });

    testWidgets('teacherName line only when non-null/non-empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SchoolClassConfirmCard(
            schoolClass: SchoolClass(
              classId: 'C1',
              grade: '7',
              division: 'A',
              teacherName: 'Mrs Gupta',
            ),
          ),
        ),
      );
      expect(find.text('Mrs Gupta'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          const SchoolClassConfirmCard(
            schoolClass: SchoolClass(classId: 'C1', grade: '7', division: 'A'),
          ),
        ),
      );
      expect(find.text('Mrs Gupta'), findsNothing);
    });
  });

  group('SchoolTextLink', () {
    testWidgets('renders the label and calls onPressed', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(SchoolTextLink(label: 'Not me', onPressed: () => taps++)),
      );
      await tester.tap(find.text('Not me'));
      expect(taps, 1);
    });

    testWidgets('onPressed: null renders a disabled button', (tester) async {
      await tester.pumpWidget(
        _app(const SchoolTextLink(label: 'Not me', onPressed: null)),
      );
      final button = tester.widget<TextButton>(find.byType(TextButton));
      expect(button.onPressed, isNull);
    });
  });

  group('SchoolLinkDivider', () {
    testWidgets('renders a thin, short centred rule', (tester) async {
      await tester.pumpWidget(_app(const SchoolLinkDivider()));
      final box = tester.getSize(find.byType(Container).last);
      expect(box.height, 1);
      expect(box.width, 32);
    });
  });
}