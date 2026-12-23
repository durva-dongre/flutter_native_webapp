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
import 'package:tapapp/features/auth_school/presentation/school_entry_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_widgets.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import '../../../support/fake_worker.dart';

/// Step 1 (SL-20, school code): restoring a session, resolving a fresh code,
/// the digit prefix, and the local/error states around `_continue`.
void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_entry_');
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

  Future<GoRouter> pump(
    WidgetTester tester, {
    required FakeWorkerAdapter adapter,
    String? schoolId,
  }) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    final router = GoRouter(
      initialLocation: schoolId == null
          ? AppRoutes.school
          : '${AppRoutes.school}?school_id=$schoolId',
      routes: [
        GoRoute(
          path: AppRoutes.school,
          builder: (_, state) => SchoolEntryScreen(
            schoolId: state.uri.queryParameters['school_id'],
          ),
        ),
        GoRoute(
          path: AppRoutes.schoolWelcome,
          builder: (_, _) => const Text('SCHOOL WELCOME'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
        ],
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

  group('restoring state', () {
    testWidgets('a school_id with the SC prefix is stripped before showing', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter, schoolId: 'SC1234');
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byType(SchoolCodeField),
          matching: find.byType(TextField),
        ),
      );
      expect(field.controller!.text, '1234');
    });

    testWidgets('a school_id with no prefix is shown as-is', (tester) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter, schoolId: '5678');
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byType(SchoolCodeField),
          matching: find.byType(TextField),
        ),
      );
      expect(field.controller!.text, '5678');
    });

    testWidgets('a lowercase prefix is stripped too (case-insensitive)', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter, schoolId: 'sc9999');
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byType(SchoolCodeField),
          matching: find.byType(TextField),
        ),
      );
      expect(field.controller!.text, '9999');
    });
  });

  group('the _restoring gate', () {
    testWidgets('while restoreSession is in flight, no code field is shown', (
      tester,
    ) async {
      // `initState` calls `_init()`, which awaits `notifier.restoreSession`
      // before `setState(() => _restoring = false)` ever runs. That await
      // suspends on the microtask queue, not on real elapsed time -- so with
      // a FakeWorkerAdapter (no real I/O), ANY call that lets the event loop
      // turn even once -- including `pump(someDuration)` -- drains that
      // microtask queue and lets `_init()` finish before the assertion
      // below runs. A duration-based pump therefore does NOT observe the
      // in-flight window; it observes the state *after* restoreSession has
      // already resolved, which is why this test used to fail: the code
      // field it expected to be absent was already on screen.
      //
      // The only way to actually see the pre-resolution frame is to check
      // the tree built by `pumpWidget` itself, before calling `pump` again
      // for anything. `pumpWidget` builds and lays out exactly one frame
      // (the initial one, with `_restoring` still true) and returns without
      // draining the microtask queue any further than that single frame
      // requires.
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
      final repo = SchoolAuthRepository(http, cache, store);
      final router = GoRouter(
        initialLocation: AppRoutes.school,
        routes: [
          GoRoute(
            path: AppRoutes.school,
            builder: (_, _) => const SchoolEntryScreen(),
          ),
          GoRoute(
            path: AppRoutes.schoolWelcome,
            builder: (_, _) => const Text('SCHOOL WELCOME'),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );

      // Assert immediately, with no further `pump` of any kind in between:
      // this is the one and only frame where `_restoring` is still true.
      expect(find.byType(SchoolCodeField), findsNothing);

      // Now let everything resolve and settle, so the test cleans up
      // without a pending timer/animation error.
      await tester.pumpAndSettle();
    });
  });

  group('the restored session path', () {
    testWidgets('restoreSession succeeds: navigates straight to schoolWelcome', (
      tester,
    ) async {
      // Seed a saved session directly (so restoreSession() succeeds at once).
      await store.saveSchoolSession({
        'school_id': 'SC1234',
        'school_token': 'tok',
        'school_name': 'ZP School',
        'expires_at': DateTime.now()
            .add(const Duration(hours: 1))
            .toIso8601String(),
      });
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter);
      expect(find.text('SCHOOL WELCOME'), findsOneWidget);
      expect(find.byType(SchoolCodeField), findsNothing);
    });
  });

  group('no restored session', () {
    testWidgets('_restoring becomes false, code field renders', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter);
      expect(find.byType(SchoolCodeField), findsOneWidget);
    });

    testWidgets('with no schoolId given, the field renders empty', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter);
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byType(SchoolCodeField),
          matching: find.byType(TextField),
        ),
      );
      expect(field.controller!.text, '');
    });
  });

  group('form interaction', () {
    testWidgets('Continue is disabled until exactly 8 digits are entered', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      await pump(tester, adapter: adapter);

      ElevatedButton currentButton() =>
          tester.widget<ElevatedButton>(find.byType(ElevatedButton));

      expect(currentButton().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '1234567');
      await tester.pump();
      expect(currentButton().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '12345678');
      await tester.pump();
      expect(currentButton().onPressed, isNotNull);
    });

    testWidgets(
      'submitting 8 digits calls resolve with the schoolCodePrefix prepended',
      (tester) async {
        final adapter = FakeWorkerAdapter(
          (_) => ok({
            'school_token': 'tok',
            'school_name': 'ZP School',
            'expires_in': 3600,
          }),
        );
        await pump(tester, adapter: adapter);
        await tester.enterText(find.byType(TextField), '12345678');
        await tester.pump();
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();

        expect(adapter.seen.single.path, '/auth/school/resolve');
        expect(adapter.seen.single.body, {'school_id': 'SC12345678'});
      },
    );

    testWidgets(
      'on success, context.push(schoolWelcome) is called (a push, not a go)',
      (tester) async {
        final adapter = FakeWorkerAdapter(
          (_) => ok({
            'school_token': 'tok',
            'school_name': 'ZP School',
            'expires_in': 3600,
          }),
        );
        await pump(tester, adapter: adapter);
        await tester.enterText(find.byType(TextField), '12345678');
        await tester.pump();
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();

        expect(find.text('SCHOOL WELCOME'), findsOneWidget);
      },
    );

    testWidgets(
      'on failure, an error banner shows and the typed digits are preserved',
      (tester) async {
        final adapter = FakeWorkerAdapter(
          (_) => failure(404, 'NOT_FOUND', 'no such school'),
        );
        await pump(tester, adapter: adapter);
        await tester.enterText(find.byType(TextField), '12345678');
        await tester.pump();
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();

        expect(find.byType(SchoolErrorBanner), findsOneWidget);
        expect(find.text('SCHOOL WELCOME'), findsNothing);
        final field = tester.widget<TextField>(
          find.descendant(
            of: find.byType(SchoolCodeField),
            matching: find.byType(TextField),
          ),
        );
        expect(field.controller!.text, '12345678');
      },
    );

    testWidgets('loading indicator shows while flow.isLoading, disabling the button', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'school_token': 'tok',
          'school_name': 'ZP School',
          'expires_in': 3600,
        }),
      );
      await pump(tester, adapter: adapter);
      await tester.enterText(find.byType(TextField), '12345678');
      await tester.pump();
      // No pumpAndSettle here: the tap kicks off the (real) async repo
      // call, which has not resolved yet after just one pumped frame, even
      // though the fake handler itself answers synchronously once awaited.
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
      await tester.pumpAndSettle();
    });
  });
}