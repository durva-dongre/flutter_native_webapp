import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:tapapp/core/cache/local_cache.dart';
import 'package:tapapp/core/cache/secure_token_store.dart';
import 'package:tapapp/core/network/http_client.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/domain/auth_school/school_auth_provider.dart';
import 'package:tapapp/domain/auth_school/school_auth_repository.dart';
import 'package:tapapp/features/auth_school/presentation/school_class_code_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_confirm_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_entry_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_language_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_name_search_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_navigation.dart';
import 'package:tapapp/features/auth_school/presentation/school_no_match_screen.dart';
import 'package:tapapp/domain/auth_school/school_models.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import '../../../support/fake_worker.dart';

/// `finishSchoolLogin`'s navigate-before-reset ordering, and `schoolRoute`'s
/// route table.
///
/// Every test here overrides `schoolAuthRepositoryProvider` with a fake,
/// in-memory-backed repository, the same as every other school test file.
/// `SchoolEntryScreen.initState` calls `restoreSession()` the instant it
/// mounts, which reads this provider -- leaving it un-overridden means the
/// *real* implementation runs instead, which opens a real Hive box on disk
/// and arms a real 10-second timeout timer inside `LocalCache.open()` that
/// outlives the test, failing the `!timersPending` invariant check and
/// starving every test that runs after it in the same file.
///
/// Several of the routed-to screens (`SchoolClassCodeScreen`,
/// `SchoolNameSearchScreen`, `SchoolConfirmScreen`, `SchoolNoMatchScreen`)
/// wrap themselves in a `SchoolFlowGuard` that immediately redirects back to
/// `AppRoutes.school` when the flow state they need (a resolved school, a
/// resolved class, or at least one match) is not present -- see each
/// screen's own `SchoolFlowGuard(ready: ...)` call. So routing straight to
/// one of those paths with a freshly-reset flow, as an earlier version of
/// this test did, makes the guard fire before the widget we actually want
/// to assert on ever gets a chance to render, and the `find.byType` lookup
/// correctly reports "0 widgets" even though the route table is fine. This
/// rewrite drives the flow notifier through `resolve` / `confirmClassCode`
/// (and, where needed, `selectLocalMatch`) before navigating to a route
/// that screen's guard depends on, mirroring exactly what the real flow
/// does on each step and what every other school screen test file already
/// does (see e.g. `school_confirm_screen_test.dart`'s
/// `containerWithMatches`).
void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_nav_');
    Hive.init(dir.path);
    values = await Hive.openBox<String>('values');
    indexes = await Hive.openBox<String>('indexes');
    cache = LocalCache.forTesting(values, indexes);
    store = SecureTokenStore(const FlutterSecureStorage());
  });

  tearDown(() async {
    await values.close();
    await indexes.close();
    await dir.delete(recursive: true);
  });

  Map<String, dynamic> schoolJson() => {
    'school_token': 'tok',
    'school_name': 'ZP School, Wagholi',
    'expires_in': 3600,
  };

  Map<String, dynamic> classJson() =>
      {'class_id': 'C1', 'grade': '7', 'division': 'A'};

  /// A container backed by a fake Worker that answers resolve, class-code
  /// resolution and roster fetches successfully -- everything the route
  /// table test needs to walk every step of the flow for real, the same
  /// way `confirmClassCode` and friends actually get called in the app.
  ProviderContainer containerWithWorkingAdapter() {
    final adapter = FakeWorkerAdapter((r) {
      if (r.path == '/auth/school/resolve') return ok(schoolJson());
      if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
      if (r.path == '/auth/school/get_class_roster') {
        return ok(const {'roster': []});
      }
      return ok(const {});
    });
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    return ProviderContainer(
      overrides: [
        schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
      ],
    );
  }

  /// A container with no fake success responses at all -- used only for
  /// the "redirects away when nothing is resolved" style assertions, where
  /// the Worker is never meant to be called successfully.
  ProviderContainer freshContainer() {
    final adapter = FakeWorkerAdapter((_) => ok(const {}));
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    return ProviderContainer(
      overrides: [
        schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
      ],
    );
  }

  Future<GoRouter> pumpSchoolRoute(
    WidgetTester tester,
    ProviderContainer container, {
    String initialLocation = AppRoutes.school,
  }) async {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [schoolRoute],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  group('schoolRoute: route table', () {
    testWidgets('/school resolves to SchoolEntryScreen', (tester) async {
      final container = freshContainer();
      addTearDown(container.dispose);
      await pumpSchoolRoute(tester, container);
      expect(find.byType(SchoolEntryScreen), findsOneWidget);
    });

    testWidgets(
      '/school/welcome resolves to SchoolLanguageScreen once a school is '
      'resolved (no guard of its own, but reads schoolLoginFlowProvider)',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);
        await container.read(schoolLoginFlowProvider.notifier).resolve('SC1234');
        final router = await pumpSchoolRoute(tester, container);

        router.go(AppRoutes.schoolWelcome);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolLanguageScreen), findsOneWidget);
      },
    );

    testWidgets(
      '/school/class resolves to SchoolClassCodeScreen once a school is '
      'resolved (its SchoolFlowGuard requires schoolInfo != null)',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);
        await container.read(schoolLoginFlowProvider.notifier).resolve('SC1234');
        final router = await pumpSchoolRoute(tester, container);

        router.go(AppRoutes.schoolClassSelect);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolClassCodeScreen), findsOneWidget);
      },
    );

    testWidgets(
      '/school/search resolves to SchoolNameSearchScreen once a class is '
      'resolved (its SchoolFlowGuard requires selectedClass != null)',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);
        final notifier = container.read(schoolLoginFlowProvider.notifier);
        await notifier.resolve('SC1234');
        await notifier.confirmClassCode('ABC123');
        final router = await pumpSchoolRoute(tester, container);

        router.go(AppRoutes.schoolNameSearch);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolNameSearchScreen), findsOneWidget);
      },
    );

    testWidgets(
      '/school/confirm resolves to SchoolConfirmScreen once a match is '
      'staged (its SchoolFlowGuard requires matches.isNotEmpty && '
      'selectedClass != null)',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);
        final notifier = container.read(schoolLoginFlowProvider.notifier);
        await notifier.resolve('SC1234');
        await notifier.confirmClassCode('ABC123');
        notifier.selectLocalMatch(
          const StudentMatch(studentId: 'S1', displayName: 'Asha'),
        );
        final router = await pumpSchoolRoute(tester, container);

        router.go(AppRoutes.schoolConfirm);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolConfirmScreen), findsOneWidget);
      },
    );

    testWidgets(
      '/school/no-match resolves to SchoolNoMatchScreen once a class is '
      'resolved (its SchoolFlowGuard requires selectedClass != null)',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);
        final notifier = container.read(schoolLoginFlowProvider.notifier);
        await notifier.resolve('SC1234');
        await notifier.confirmClassCode('ABC123');
        final router = await pumpSchoolRoute(tester, container);

        router.go(AppRoutes.schoolNoMatch);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolNoMatchScreen), findsOneWidget);
      },
    );

    testWidgets(
      'without any resolved state, a guarded sub-route redirects back to '
      '/school instead of rendering (documents the guard, not a bug)',
      (tester) async {
        final container = freshContainer();
        addTearDown(container.dispose);
        final router = await pumpSchoolRoute(tester, container);

        router.go(AppRoutes.schoolClassSelect);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolClassCodeScreen), findsNothing);
        expect(find.byType(SchoolEntryScreen), findsOneWidget);
      },
    );

    testWidgets('school_id query param is forwarded to SchoolEntryScreen', (
      tester,
    ) async {
      final container = freshContainer();
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '${AppRoutes.school}?school_id=SC1234',
        routes: [schoolRoute],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final screen = tester.widget<SchoolEntryScreen>(
        find.byType(SchoolEntryScreen),
      );
      expect(screen.schoolId, 'SC1234');
    });

    testWidgets(
      'screens reached by push (not go) can be popped back to the step '
      'before',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);
        await container.read(schoolLoginFlowProvider.notifier).resolve('SC1234');
        final router = await pumpSchoolRoute(tester, container);

        router.push(AppRoutes.schoolWelcome);
        await tester.pumpAndSettle();
        expect(find.byType(SchoolLanguageScreen), findsOneWidget);
        expect(router.canPop(), isTrue);

        router.pop();
        await tester.pumpAndSettle();
        expect(find.byType(SchoolEntryScreen), findsOneWidget);
      },
    );
  });

  group('finishSchoolLogin', () {
    testWidgets(
      'navigates to Home before resetting schoolLoginFlowProvider, '
      'avoiding the bounce-back bug the function doc comment describes',
      (tester) async {
        final container = containerWithWorkingAdapter();
        addTearDown(container.dispose);

        // Seed the flow with a resolved class, so a still-mounted
        // SchoolFlowGuard reading `selectedClass != null` would redirect
        // back to AppRoutes.school the instant that state is cleared.
        final notifier = container.read(schoolLoginFlowProvider.notifier);
        await notifier.resolve('SC1234');
        await notifier.confirmClassCode('ABC123');

        final router = GoRouter(
          initialLocation: AppRoutes.schoolConfirm,
          routes: [
            GoRoute(
              path: AppRoutes.schoolConfirm,
              // finishSchoolLogin takes a WidgetRef, not a bare
              // ProviderContainer, so it must be invoked from inside the
              // widget tree via a Consumer (which hands back a real
              // WidgetRef backed by this same container through
              // UncontrolledProviderScope below) rather than passed the
              // container directly.
              builder: (_, _) => Consumer(
                builder: (context, ref, _) => ElevatedButton(
                  onPressed: () => finishSchoolLogin(context, ref),
                  child: const Text('FINISH'),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.home,
              builder: (_, _) => const Text('HOME PAGE'),
            ),
            GoRoute(
              path: AppRoutes.school,
              builder: (_, _) => const Text('SCHOOL ENTRY (bounce-back bug)'),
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

        await tester.tap(find.text('FINISH'));
        // One frame: context.go(home) has run; the postFrameCallback that
        // resets the flow provider has not fired yet.
        await tester.pump();
        expect(find.text('HOME PAGE'), findsOneWidget);
        expect(
          find.text('SCHOOL ENTRY (bounce-back bug)'),
          findsNothing,
          reason: 'must not bounce back to /school before landing on Home',
        );

        // Let the postFrameCallback run: the flow state resets, but we're
        // already on Home and no guard is in the tree to react to it.
        await tester.pumpAndSettle();
        expect(find.text('HOME PAGE'), findsOneWidget);
        expect(container.read(schoolLoginFlowProvider).schoolInfo, isNull);
      },
    );
  });
}