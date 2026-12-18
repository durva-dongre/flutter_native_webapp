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
import 'package:tapapp/domain/auth_school/school_login_flow.dart';
import 'package:tapapp/features/auth_school/presentation/school_class_code_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_rate_limited_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_widgets.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import '../../../support/fake_worker.dart';

/// SL-20 / SL-20a / SL-20b: the class-code screen's three-way failure split
/// (not-found, rate-limited, generic) plus the happy path.
///
/// FIX LOG (this revision): the first SL-20b test used to call a bare
/// `pumpAndSettle()` the instant `SchoolRateLimitedScreen` mounted.
/// `SchoolRateLimitedScreen` starts a REAL wall-clock `Timer.periodic`
/// (ticking every second, for up to 5 real minutes) the moment it's built
/// -- `pumpAndSettle` cannot return while that timer keeps re-arming
/// itself, so the test had to wait out the full real countdown before it
/// could "settle," blowing past the suite's timeout. Fixed by replacing
/// that `pumpAndSettle()` with a couple of short bounded `pump()` calls,
/// exactly like this file's *second* SL-20b test already does correctly.
void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_class_code_');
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

  ProviderContainer containerResolvedSchool(FakeWorkerAdapter adapter) {
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    final container = ProviderContainer(
      overrides: [
        schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
      ],
    );
    return container;
  }

  SchoolLoginFlowNotifier notifierOf(ProviderContainer c) =>
      c.read(schoolLoginFlowProvider.notifier);

  Future<GoRouter> pumpWithContainer(
    WidgetTester tester,
    ProviderContainer container, {
    bool resolveFirst = true,
  }) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    if (resolveFirst) {
      await notifierOf(container).resolve('SC1234');
    }
    final router = GoRouter(
      initialLocation: AppRoutes.schoolClassSelect,
      routes: [
        GoRoute(
          path: AppRoutes.schoolClassSelect,
          builder: (_, _) => const SchoolClassCodeScreen(),
        ),
        GoRoute(
          path: AppRoutes.school,
          builder: (_, _) => const Text('SCHOOL ENTRY'),
        ),
        GoRoute(
          path: AppRoutes.schoolNameSearch,
          builder: (_, _) => const Text('NAME SEARCH'),
        ),
      ],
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

  group('guard', () {
    testWidgets('redirects when schoolInfo is null', (tester) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      final container = containerResolvedSchool(adapter);
      addTearDown(container.dispose);
      await pumpWithContainer(tester, container, resolveFirst: false);
      expect(find.text('SCHOOL ENTRY'), findsOneWidget);
    });
  });

  group('happy path', () {
    testWidgets(
      'typing a 6-char code auto-submits and renders the confirm card',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') {
            return ok({'class_id': 'C1', 'grade': '7', 'division': 'A'});
          }
          return ok(const {'roster': []});
        });
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.enterText(find.byType(TextField), 'ABC123');
        await tester.pumpAndSettle();

        expect(find.byType(SchoolClassConfirmCard), findsOneWidget);
        expect(find.byType(SchoolCodeField), findsNothing);
        expect(find.byType(SchoolErrorBanner), findsNothing);
        expect(find.text("Yes, that's my class"), findsOneWidget);
      },
    );
  });

  group('SL-20a: not found', () {
    ProviderContainer notFoundContainer() {
      final adapter = FakeWorkerAdapter((r) {
        if (r.path == '/auth/school/resolve') {
          return ok({
            'school_token': 'tok',
            'school_name': 'ZP School',
            'expires_in': 3600,
          });
        }
        return failure(404, 'NOT_FOUND', 'no such class');
      });
      return containerResolvedSchool(adapter);
    }

    testWidgets('red boxes, digits still populated, generic banner suppressed', (
      tester,
    ) async {
      final container = notFoundContainer();
      addTearDown(container.dispose);
      await pumpWithContainer(tester, container);

      await tester.enterText(find.byType(TextField), 'ZZZZZZ');
      await tester.pumpAndSettle();

      expect(
        find.text("We couldn't find that code. Check with your teacher."),
        findsOneWidget,
      );
      expect(find.byType(SchoolErrorBanner), findsNothing);
      expect(find.byType(SchoolCodeField), findsOneWidget);
    });

    testWidgets('editing a digit afterward clears the red state', (
      tester,
    ) async {
      final container = notFoundContainer();
      addTearDown(container.dispose);
      await pumpWithContainer(tester, container);

      await tester.enterText(find.byType(TextField), 'ZZZZZZ');
      await tester.pumpAndSettle();
      expect(
        find.text("We couldn't find that code. Check with your teacher."),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'ZZZZZY');
      await tester.pump();
      expect(
        find.text("We couldn't find that code. Check with your teacher."),
        findsNothing,
      );
    });
  });

  group('SL-20b: rate limited', () {
    testWidgets(
      'the whole form is replaced by SchoolRateLimitedScreen',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School',
              'expires_in': 3600,
            });
          }
          return failure(429, 'RATE_LIMITED', 'too many tries');
        });
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.enterText(find.byType(TextField), 'ABC123');
        // FIX: no pumpAndSettle here. The moment SchoolRateLimitedScreen
        // mounts it starts a real (wall-clock) Timer.periodic for up to 5
        // real minutes. pumpAndSettle would have to wait out that whole
        // countdown before it can report "settled" -- exactly what was
        // timing out this test. A couple of bounded pumps are enough to
        // let the resolve call land and the screen swap take effect.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(SchoolCodeField), findsNothing);
        expect(find.byType(SchoolRateLimitedScreen), findsOneWidget);
      },
    );

    testWidgets(
      'onExpired flips _rateLimited back to false and the normal form reappears',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School',
              'expires_in': 3600,
            });
          }
          return failure(429, 'RATE_LIMITED', 'too many tries');
        });
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.enterText(find.byType(TextField), 'ABC123');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(SchoolRateLimitedScreen), findsOneWidget);

        // Fast-forward the countdown to 0 to trigger onExpired -- bounded
        // pumps, one real second each, never pumpAndSettle while the timer
        // is live.
        final rateLimited = tester.widget<SchoolRateLimitedScreen>(
          find.byType(SchoolRateLimitedScreen),
        );
        for (var i = 0; i < rateLimited.lockedFor.inSeconds + 2; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(SchoolRateLimitedScreen), findsNothing);
        expect(find.byType(SchoolCodeField), findsOneWidget);
      },
    );
  });

  group('generic failure', () {
    testWidgets(
      'neither codeNotFound nor rateLimited set; the ordinary banner renders',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School',
              'expires_in': 3600,
            });
          }
          return failure(502, 'UPSTREAM_ERROR', 'transient');
        });
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.enterText(find.byType(TextField), 'ABC123');
        await tester.pumpAndSettle();

        expect(find.byType(SchoolErrorBanner), findsOneWidget);
        expect(find.byType(SchoolRateLimitedScreen), findsNothing);
        expect(
          find.text("We couldn't find that code. Check with your teacher."),
          findsNothing,
        );
      },
    );
  });

  group('resolved -> confirm flow', () {
    testWidgets(
      'tapping "Yes, that\'s my class" pushes to schoolNameSearch',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') {
            return ok({'class_id': 'C1', 'grade': '7', 'division': 'A'});
          }
          return ok(const {'roster': []});
        });
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.enterText(find.byType(TextField), 'ABC123');
        await tester.pumpAndSettle();
        await tester.tap(find.text("Yes, that's my class"));
        await tester.pumpAndSettle();

        expect(find.text('NAME SEARCH'), findsOneWidget);
      },
    );
  });

  group('switch school link', () {
    testWidgets(
      'forgetSchool() runs and navigation goes to AppRoutes.school',
      (tester) async {
        final adapter = FakeWorkerAdapter(
          (_) => ok({
            'school_token': 'tok',
            'school_name': 'ZP School',
            'expires_in': 3600,
          }),
        );
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.tap(find.text('Wrong school? Use a different code'));
        await tester.pumpAndSettle();

        expect(find.text('SCHOOL ENTRY'), findsOneWidget);
        final repo = await container.read(schoolAuthRepositoryProvider.future);
        expect(await repo.restoreSession(), isNull);
      },
    );
  });

  group('loading state', () {
    testWidgets(
      'isResolvingClass disables submit and disables the code field',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School',
              'expires_in': 3600,
            });
          }
          return ok({'class_id': 'C1', 'grade': '7', 'division': 'A'});
        });
        final container = containerResolvedSchool(adapter);
        addTearDown(container.dispose);
        await pumpWithContainer(tester, container);

        await tester.enterText(find.byType(TextField), 'ABC123');
        await tester.pump();

        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.enabled, isFalse);
        await tester.pumpAndSettle();
      },
    );
  });
}