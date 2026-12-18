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
import 'package:tapapp/features/auth_school/presentation/school_no_match_screen.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import '../../../support/fake_worker.dart';

/// The terminal "we couldn't find you" state (replaces the removed
/// self-registration screen, v5).
void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_no_match_');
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

  Future<ProviderContainer> containerWithResolvedClass() async {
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
      return ok({'roster': []});
    });
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    final container = ProviderContainer(
      overrides: [
        schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
      ],
    );
    await container.read(schoolLoginFlowProvider.notifier).resolve('SC1234');
    await container.read(schoolLoginFlowProvider.notifier).confirmClassCode('ABC123');
    return container;
  }

  Future<void> pump(WidgetTester tester, ProviderContainer container) async {
    tester.view.physicalSize = const Size(375, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final router = GoRouter(
      initialLocation: AppRoutes.schoolNoMatch,
      routes: [
        GoRoute(
          path: AppRoutes.schoolNoMatch,
          builder: (_, _) => const SchoolNoMatchScreen(),
        ),
        GoRoute(
          path: '/before',
          builder: (_, _) => const Text('BEFORE PAGE'),
        ),
        GoRoute(
          path: AppRoutes.school,
          builder: (_, _) => const Text('SCHOOL ENTRY'),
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
  }

  group('guard', () {
    testWidgets('redirect when selectedClass == null', (tester) async {
      final adapter = FakeWorkerAdapter((_) => ok({}));
      final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
      final repo = SchoolAuthRepository(http, cache, store);
      final container = ProviderContainer(
        overrides: [
          schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
        ],
      );
      addTearDown(container.dispose);
      await pump(tester, container);
      expect(find.text('SCHOOL ENTRY'), findsOneWidget);
    });
  });

  testWidgets('renders the title and body', (tester) async {
    final container = await containerWithResolvedClass();
    addTearDown(container.dispose);
    await pump(tester, container);

    expect(find.text("We couldn't find you"), findsOneWidget);
    expect(
      find.text(
        "We couldn't find your name anywhere at this school. Please ask your teacher for help.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('"Try another name" pops back to the name search screen', (
    tester,
  ) async {
    final container = await containerWithResolvedClass();
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(375, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final router = GoRouter(
      initialLocation: '/before',
      routes: [
        GoRoute(path: '/before', builder: (_, _) => const Text('BEFORE PAGE')),
        GoRoute(
          path: AppRoutes.schoolNoMatch,
          builder: (_, _) => const SchoolNoMatchScreen(),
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
    router.push(AppRoutes.schoolNoMatch);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Try another name'));
    await tester.pumpAndSettle();

    expect(find.text('BEFORE PAGE'), findsOneWidget);
  });

  testWidgets(
    '"Switch school" link calls forgetSchool() then goes to AppRoutes.school',
    (tester) async {
      final container = await containerWithResolvedClass();
      addTearDown(container.dispose);
      await pump(tester, container);

      await tester.tap(find.text('Wrong school? Use a different code'));
      await tester.pumpAndSettle();

      expect(find.text('SCHOOL ENTRY'), findsOneWidget);
      final repo = await container.read(schoolAuthRepositoryProvider.future);
      expect(await repo.restoreSession(), isNull);
    },
  );
}