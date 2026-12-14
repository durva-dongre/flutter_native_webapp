import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/domain/profile/active_profile_model.dart';
import 'package:tapapp/domain/profile/profile_provider.dart';
import 'package:tapapp/features/welcome/presentation/welcome_screen.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/widgets/tap_buddy_disc.dart';

/// R-3: after the student is chosen there is a "Welcome back" screen. The
/// Continue button works at once: a tester waited 5 seconds for nothing.
Future<void> _pumpFor(
  WidgetTester tester,
  String? name, {
  String? grade,
}) async {
  final router = GoRouter(
    initialLocation: AppRoutes.welcome,
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        builder: (_, _) => const WelcomeBackScreen(),
      ),
      GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('HOME')),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeProfileProvider.overrideWith(
          (ref) async => ActiveProfileModel(
            phone: '',
            learnerId: 'S1',
            studentName: name,
            grade: grade,
          ),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Continue works at once and goes Home', (tester) async {
    var done = 0;
    final router = GoRouter(
      initialLocation: AppRoutes.welcome,
      routes: [
        GoRoute(
          path: AppRoutes.welcome,
          builder: (_, _) => WelcomeBackScreen(onDone: () => done++),
        ),
        GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('HOME')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeProfileProvider.overrideWith(
            (ref) async => const ActiveProfileModel(
              phone: '',
              learnerId: 'S1',
              studentName: 'Asha',
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(); // no waiting: the screen is just shown

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNotNull, reason: 'enabled without a wait');

    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(done, 1);
    expect(find.text('HOME'), findsOneWidget);
  });

  // Product team (copy sheet TXT-0113, 10 Dec): the heading says the class the
  // student is in now. The class comes with the login (`grade`).
  group('the welcome heading follows the design', () {
    testWidgets('one heading with both lines, the first name only', (
      tester,
    ) async {
      await _pumpFor(tester, 'Aarav Kumar', grade: '6');
      expect(
        find.text(
          "Welcome back, Aarav!\nYou're now in Class 6! Let's see what's new.",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Kumar'), findsNothing);
    });

    testWidgets('the class is not known: no class line', (tester) async {
      for (final none in [null, '', '  ']) {
        await _pumpFor(tester, 'Aarav', grade: none);
        expect(
          find.text("Welcome back, Aarav!\nLet's see what's new."),
          findsOneWidget,
          reason: 'grade: "$none"',
        );
        expect(find.textContaining('Class'), findsNothing);
      }
    });

    testWidgets('the heading is bold, dark and 24', (tester) async {
      await _pumpFor(tester, 'Aarav Kumar', grade: '6');
      final style = tester
          .widget<Text>(find.textContaining('Welcome back'))
          .style;
      expect(style?.fontSize, 24);
      expect(style?.fontWeight, FontWeight.w700);
      expect(style?.color, const Color(0xFF1C1C21));
    });

    testWidgets('the old question is gone', (tester) async {
      await _pumpFor(tester, 'Aarav Kumar', grade: '6');
      expect(find.textContaining('Are you ready for a New Year'), findsNothing);
    });

    testWidgets('a name with a trailing space has no space before "!"', (
      tester,
    ) async {
      await _pumpFor(tester, 'Supriya ', grade: '6');
      expect(find.textContaining('Supriya!'), findsOneWidget);
      expect(find.textContaining('Supriya !'), findsNothing);
    });

    testWidgets('no name: "there"', (tester) async {
      await _pumpFor(tester, null, grade: '6');
      expect(find.textContaining('Welcome back, there!'), findsOneWidget);
    });

    test('the Hindi text, with and without the class', () {
      final hi = lookupAppLocalizations(const Locale('hi'));
      expect(
        hi.welcomeHeading('Aarav', '6'),
        'Aarav, तुम्हें फिर से देखकर अच्छा लगा!\n'
        'अब तुम क्लास 6 में हो! चलो, देखते हैं क्या नया है।',
      );
      expect(
        hi.welcomeHeadingNoClass('Aarav'),
        'Aarav, तुम्हें फिर से देखकर अच्छा लगा!\nचलो, देखते हैं क्या नया है।',
      );
    });
  });

  // Figma desktop F1-04 (1440): logos 97 x 99 and 275 x 65 at the two ends of a
  // 1200 container, a 438 circle, and a Continue button 461 x 80.
  testWidgets('desktop: the Figma sizes', (tester) async {
    tester.view.physicalSize = const Size(1440, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await _pumpFor(tester, 'Aarav Kumar', grade: '5');
    final button = find.byType(ElevatedButton);
    expect(tester.getSize(button), const Size(461, 80));
    expect(tester.getCenter(button).dx, 720);
    final gov = tester.getRect(
      find.byWidgetPredicate((w) => w is Image && w.width == 97),
    );
    final tap = tester.getRect(
      find.byWidgetPredicate((w) => w is Image && w.width == 275),
    );
    expect(
      [gov.left, gov.size, tap.right, tap.size],
      [120, const Size(97, 99), 1320, const Size(275, 65)],
    );
    final circle = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is SizedBox && w.width == 438 && w.height == 438,
      ),
    );
    expect(circle.top, 163, reason: '32 + 99 + 32 under the page top');
    expect(
      tester.getTopLeft(find.byType(Text).first).dy,
      greaterThan(circle.bottom),
    );
  });

  // Figma M-F1-04 (375): a 240 circle under the logos, the 24 / 32 heading and
  // a Continue button 343 x 56, 16 between each.
  testWidgets('mobile: the Figma sizes', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await _pumpFor(tester, 'Aarav Kumar', grade: '5');
    expect(tester.getSize(find.byType(ElevatedButton)), const Size(343, 56));
    final disc = tester.getRect(find.byType(TapBuddyDisc));
    expect(disc.width, closeTo(240, 0.01));
    expect(disc.height, closeTo(240, 0.01));
    expect(disc.top, closeTo(12 + 57.261 + 16, 0.01), reason: 'top aligned');
    final heading = find.textContaining('Aarav');
    expect(tester.getTopLeft(heading).dy - disc.bottom, 16);
  });
}
