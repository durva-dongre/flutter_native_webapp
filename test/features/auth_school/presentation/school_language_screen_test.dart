import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tapapp/core/constants/app_constants.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/domain/auth_school/school_auth_provider.dart';
import 'package:tapapp/features/auth_school/presentation/school_language_screen.dart';
import 'package:tapapp/shared/widgets/tap_buddy_disc.dart';

/// SL-10 ("Namaste! I'm TAP Buddy"): logos, language pills, Start button and
/// its navigation, with the explicit non-reset guarantee for
/// `schoolLoginFlowProvider`.
Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(375, 812),
}) async {
  await _setSize(tester, size);
  final router = GoRouter(
    initialLocation: AppRoutes.schoolWelcome,
    routes: [
      GoRoute(
        path: AppRoutes.schoolWelcome,
        builder: (_, _) => const SchoolLanguageScreen(),
      ),
      GoRoute(
        path: AppRoutes.schoolClassSelect,
        builder: (_, _) => const Text('CLASS CODE SCREEN'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(child: MaterialApp.router(routerConfig: router)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders both logos at the correct sizes per breakpoint (wide)', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1024, 900));
    final govImg = tester.widget<Image>(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            (w.image as AssetImage).assetName == 'assets/logos/gov-logo.png',
      ),
    );
    final tapImg = tester.widget<Image>(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            (w.image as AssetImage).assetName == 'assets/logos/tap_logo.png',
      ),
    );
    expect([govImg.width, govImg.height], [97, 99]);
    expect([tapImg.width, tapImg.height], [275, 65]);
  });

  testWidgets('renders both logos at the narrow sizes', (tester) async {
    await _pump(tester, size: const Size(375, 812));
    final govImg = tester.widget<Image>(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            (w.image as AssetImage).assetName == 'assets/logos/gov-logo.png',
      ),
    );
    final tapImg = tester.widget<Image>(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            (w.image as AssetImage).assetName == 'assets/logos/tap_logo.png',
      ),
    );
    expect(govImg.width, 56);
    expect(govImg.height, closeTo(57.261, 0.01));
    expect(tapImg.width, 150);
    expect(tapImg.height, closeTo(35.543, 0.01));
  });

  testWidgets('TapBuddyDisc sized 220 wide, 160 narrow', (tester) async {
    await _pump(tester, size: const Size(1024, 900));
    expect(tester.getSize(find.byType(TapBuddyDisc)).width, 220);

    await _pump(tester, size: const Size(375, 812));
    expect(tester.getSize(find.byType(TapBuddyDisc)).width, 160);
  });

  testWidgets('English is the default selected language', (tester) async {
    await _pump(tester);
    final englishPill = tester.widget<Container>(
      find
          .ancestor(of: find.text('English'), matching: find.byType(Container))
          .first,
    );
    final decoration = englishPill.decoration! as BoxDecoration;
    // The selected pill is filled with the accent colour, not white.
    expect(decoration.color, isNot(Colors.white));
  });

  testWidgets('only the first two supportedLanguages are offered', (
    tester,
  ) async {
    await _pump(tester);
    final offered = AppConstants.supportedLanguages.take(2).toList();
    for (final lang in offered) {
      expect(find.text(lang.nativeLabel), findsOneWidget);
    }
    if (AppConstants.supportedLanguages.length > 2) {
      for (final lang in AppConstants.supportedLanguages.skip(2)) {
        expect(find.text(lang.nativeLabel), findsNothing);
      }
    }
  });

  testWidgets(
    'tapping a language pill changes selection without triggering navigation',
    (tester) async {
      await _pump(tester);
      final hindi = AppConstants.supportedLanguages[1];
      await tester.tap(find.text(hindi.nativeLabel));
      await tester.pump();
      final hindiPill = tester.widget<Container>(
        find
            .ancestor(
              of: find.text(hindi.nativeLabel),
              matching: find.byType(Container),
            )
            .first,
      );
      expect((hindiPill.decoration! as BoxDecoration).color, isNot(Colors.white));
      expect(find.text('CLASS CODE SCREEN'), findsNothing);
    },
  );

  testWidgets('the Hear again pill is present, tapping it is a no-op', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Hear again'), findsOneWidget);
    await tester.tap(find.text('Hear again'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('CLASS CODE SCREEN'), findsNothing);
  });

  group('schoolName text', () {
    testWidgets('hidden when schoolInfo is null', (tester) async {
      await _pump(tester);
      // No schoolInfo has been resolved in this test's container, so no name
      // text shows below Start.
      final matches = find.textContaining('ZP School');
      expect(matches, findsNothing);
    });
  });

  testWidgets('"Start" pushes schoolClassSelect with a lang query param', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('CLASS CODE SCREEN'), findsOneWidget);
  });

  testWidgets('the lang query param reflects the selected pill (English)', (
    tester,
  ) async {
    String? pushed;
    await _setSize(tester, const Size(375, 812));
    final router = GoRouter(
      initialLocation: AppRoutes.schoolWelcome,
      routes: [
        GoRoute(
          path: AppRoutes.schoolWelcome,
          builder: (_, _) => const SchoolLanguageScreen(),
        ),
        GoRoute(
          path: AppRoutes.schoolClassSelect,
          builder: (_, state) {
            pushed = state.uri.toString();
            return const Text('CLASS CODE SCREEN');
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(pushed, contains('lang=en'));
  });

  testWidgets('the lang query param reflects the selected pill (Hindi)', (
    tester,
  ) async {
    String? pushed;
    await _setSize(tester, const Size(375, 812));
    final router = GoRouter(
      initialLocation: AppRoutes.schoolWelcome,
      routes: [
        GoRoute(
          path: AppRoutes.schoolWelcome,
          builder: (_, _) => const SchoolLanguageScreen(),
        ),
        GoRoute(
          path: AppRoutes.schoolClassSelect,
          builder: (_, state) {
            pushed = state.uri.toString();
            return const Text('CLASS CODE SCREEN');
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    await tester.pumpAndSettle();
    final hindi = AppConstants.supportedLanguages[1];
    await tester.tap(find.text(hindi.nativeLabel));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(pushed, contains('lang=${hindi.code}'));
  });

  testWidgets(
    'schoolLoginFlowProvider is not reset by Start (doc comment guarantee)',
    (tester) async {
      await _setSize(tester, const Size(375, 812));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: AppRoutes.schoolWelcome,
        routes: [
          GoRoute(
            path: AppRoutes.schoolWelcome,
            builder: (_, _) => const SchoolLanguageScreen(),
          ),
          GoRoute(
            path: AppRoutes.schoolClassSelect,
            builder: (_, _) => const Text('CLASS CODE SCREEN'),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final before = container.read(schoolLoginFlowProvider);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      final after = container.read(schoolLoginFlowProvider);
      expect(after.schoolId, before.schoolId);
      expect(after.schoolInfo, before.schoolInfo);
    },
  );

  testWidgets(
    '"Teacher? Sign in" link renders but is an unimplemented no-op',
    (tester) async {
      await _pump(tester);
      expect(find.text('Teacher? Sign in'), findsOneWidget);
      await tester.tap(find.text('Teacher? Sign in'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('CLASS CODE SCREEN'), findsNothing);
    },
  );

  testWidgets('the Hindi pill renders without a layout overflow exception', (
    tester,
  ) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
  });
}