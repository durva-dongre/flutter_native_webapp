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
import 'package:tapapp/features/auth_school/presentation/school_name_search_screen.dart';
import 'package:tapapp/features/auth_school/presentation/school_widgets.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import '../../../support/fake_worker.dart';

/// SL-40 (plain local match) and SL-40a ("did you mean" / close names). This
/// is the richest of the school screens: the local-vs-server list switch,
/// the "This is me" button's visibility rules, and the various links.
void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_search_');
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

  Map<String, dynamic> classJson() =>
      {'class_id': 'C1', 'grade': '7', 'division': 'A'};

  Future<ProviderContainer> containerWithClassAndRoster(
    List<Map<String, dynamic>> roster, {
    FakeWorkerAdapter? overrideAdapter,
  }) async {
    final adapter = overrideAdapter ?? FakeWorkerAdapter((r) {
      if (r.path == '/auth/school/resolve') {
        return ok({
          'school_token': 'tok',
          'school_name': 'ZP School, Wagholi',
          'expires_in': 3600,
        });
      }
      if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
      if (r.path == '/auth/school/get_class_roster') return ok({'roster': roster});
      return ok({});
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
    // Poll until the background roster warm-up has landed.
    final end = DateTime.now().add(const Duration(seconds: 2));
    while (DateTime.now().isBefore(end)) {
      final r = await container.read(schoolAuthRepositoryProvider.future);
      if (r.cachedRoster('C1') != null) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return container;
  }

  Future<void> pump(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    tester.view.physicalSize = const Size(375, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final router = GoRouter(
      initialLocation: AppRoutes.schoolNameSearch,
      routes: [
        GoRoute(
          path: AppRoutes.schoolNameSearch,
          builder: (_, _) => const SchoolNameSearchScreen(),
        ),
        GoRoute(
          path: AppRoutes.school,
          builder: (_, _) => const Text('SCHOOL ENTRY'),
        ),
        GoRoute(
          path: AppRoutes.schoolConfirm,
          builder: (_, _) => const Text('CONFIRM SCREEN'),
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

  group('initial state', () {
    testWidgets('the text field autofocuses on first appearance', (
      tester,
    ) async {
      final container = await containerWithClassAndRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      addTearDown(container.dispose);
      await pump(tester, container);
      final focusNode = tester
          .widget<TextField>(find.byType(TextField))
          .focusNode;
      expect(focusNode!.hasFocus, isTrue);
    });

    testWidgets(
      'seeded from flow.query, filterLocal runs via postFrameCallback',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Asha'},
        ]);
        addTearDown(container.dispose);
        container.read(schoolLoginFlowProvider.notifier).filterLocal('Asha');
        await pump(tester, container);
        expect(find.text('Asha'), findsWidgets);
      },
    );
  });

  group('SL-40: plain local match flow', () {
    testWidgets(
      'typing a matching name renders SchoolOptionRow(s) with phoneLast2',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Asha', 'phone_last2': '89'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Asha');
        await tester.pump();

        expect(find.byType(SchoolOptionRow), findsOneWidget);
        expect(find.text('+91 ••••• ••89'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping a row calls selectLocalMatch then pushes to schoolConfirm',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Asha'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Asha');
        await tester.pump();
        await tester.tap(find.text('Asha'));
        await tester.pumpAndSettle();

        expect(find.text('CONFIRM SCREEN'), findsOneWidget);
        final state = container.read(schoolLoginFlowProvider);
        expect(state.matches.single.studentId, 'S1');
      },
    );

    testWidgets('no "This is me" button appears in this state', (
      tester,
    ) async {
      final container = await containerWithClassAndRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      addTearDown(container.dispose);
      await pump(tester, container);

      await tester.enterText(find.byType(TextField), 'Asha');
      await tester.pump();

      expect(find.text('This is me'), findsNothing);
    });
  });

  group('SL-40a: close-names / did you mean', () {
    testWidgets(
      'no local matches, query >= 2 letters: renders noOneCalled and didYouMean',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Zaara Khan'},
          {'student_id': 'S2', 'name1': 'Zahra Shaikh'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Za');
        await tester.pump();

        expect(find.textContaining('No one called'), findsOneWidget);
        expect(find.text('Did you mean one of these?'), findsOneWidget);
        expect(find.byType(SchoolOptionRow), findsNWidgets(2));
      },
    );

    testWidgets(
      'selecting a suggestion marks it picked without navigating',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Zaara Khan'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Za');
        await tester.pump();
        await tester.tap(find.text('Zaara Khan'));
        await tester.pumpAndSettle();

        expect(find.text('CONFIRM SCREEN'), findsNothing);
        expect(find.text('Selected'), findsOneWidget);
      },
    );

    testWidgets(
      '"This is me" renders only in this state, disabled until picked',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Zaara Khan'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Za');
        await tester.pump();

        expect(find.text('This is me'), findsOneWidget);
        final button = find.ancestor(
          of: find.text('This is me'),
          matching: find.byType(GestureDetector),
        );
        // Tapping while disabled (nothing picked) does nothing.
        await tester.tap(button.first, warnIfMissed: false);
        await tester.pump();
        expect(find.text('CONFIRM SCREEN'), findsNothing);
      },
    );

    testWidgets(
      'picking a suggestion enables "This is me", tapping confirms and finishes',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School, Wagholi',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
          if (r.path == '/auth/school/get_class_roster') {
            return ok({
              'roster': [
                {'student_id': 'S1', 'name1': 'Zaara Khan'},
              ],
            });
          }
          if (r.path == '/auth/school/confirm') {
            return ok({
              'token': 'stok',
              'student_id': 'S1',
              'name': 'Zaara Khan',
              'grade': '7',
            });
          }
          return ok({});
        });
        final container = await containerWithClassAndRoster(
          [],
          overrideAdapter: adapter,
        );
        addTearDown(container.dispose);

        tester.view.physicalSize = const Size(375, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        final router = GoRouter(
          initialLocation: AppRoutes.schoolNameSearch,
          routes: [
            GoRoute(
              path: AppRoutes.schoolNameSearch,
              builder: (_, _) => const SchoolNameSearchScreen(),
            ),
            GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('HOME PAGE')),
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

        await tester.enterText(find.byType(TextField), 'Za');
        await tester.pump();
        await tester.tap(find.text('Zaara Khan'));
        await tester.pump();
        await tester.tap(find.text('This is me'));
        await tester.pumpAndSettle();

        expect(find.text('HOME PAGE'), findsOneWidget);
      },
    );

    testWidgets(
      'the "Join as new student" link sits below the suggestions and the button',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Zaara Khan'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Za');
        await tester.pump();

        final rowY = tester.getTopLeft(find.text('Zaara Khan')).dy;
        final buttonY = tester.getTopLeft(find.text('This is me')).dy;
        final linkY = tester.getTopLeft(find.textContaining('Join')).dy;
        expect(rowY, lessThan(buttonY));
        expect(buttonY, lessThan(linkY));
      },
    );
  });

  group('across-school search', () {
    testWidgets(
      'tapping "Join as new student" with an empty name shows a local error, no call',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Zaara Khan'},
        ]);
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), '');
        await tester.pump();
        // Need the join link visible: type then clear so we're back to the
        // default (non-close-names) state with the link present.
        await tester.tap(find.textContaining('Join'));
        await tester.pumpAndSettle();

        expect(find.byType(SchoolErrorBanner), findsOneWidget);
      },
    );

    testWidgets(
      'with a non-empty name, calls searchStudents and sets showingServerResult',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School, Wagholi',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
          if (r.path == '/auth/school/get_class_roster') return ok({'roster': []});
          return ok({
            'results': [
              {'student_id': 'S9', 'display_name': 'Priya'},
            ],
            'found_via': 'school_search',
          });
        });
        final container = await containerWithClassAndRoster(
          [],
          overrideAdapter: adapter,
        );
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Priya');
        await tester.pump();
        await tester.tap(find.textContaining('Join'));
        await tester.pumpAndSettle();

        expect(find.text('Priya'), findsOneWidget);
      },
    );

    testWidgets(
      'on success with schoolSearch and matches: schoolConfirmPromptWide shown, no phone line',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School, Wagholi',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
          if (r.path == '/auth/school/get_class_roster') return ok({'roster': []});
          return ok({
            'results': [
              {'student_id': 'S9', 'display_name': 'Priya'},
            ],
            'found_via': 'school_search',
          });
        });
        final container = await containerWithClassAndRoster(
          [],
          overrideAdapter: adapter,
        );
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Priya');
        await tester.pump();
        await tester.tap(find.textContaining('Join'));
        await tester.pumpAndSettle();

        expect(
          find.text('We found this at your school, not in your class yet.'),
          findsOneWidget,
        );
        expect(find.textContaining('•'), findsNothing);
      },
    );

    testWidgets(
      'on success with empty matches and a non-empty query: schoolNoMatchAnywhere',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School, Wagholi',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
          if (r.path == '/auth/school/get_class_roster') return ok({'roster': []});
          return ok({'results': [], 'found_via': 'school_search'});
        });
        final container = await containerWithClassAndRoster(
          [],
          overrideAdapter: adapter,
        );
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Nobody');
        await tester.pump();
        await tester.tap(find.textContaining('Join'));
        await tester.pumpAndSettle();

        expect(
          find.text("We couldn't find that name anywhere at this school."),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'a server-match row tapped pushes to confirm the same as the local list',
      (tester) async {
        final adapter = FakeWorkerAdapter((r) {
          if (r.path == '/auth/school/resolve') {
            return ok({
              'school_token': 'tok',
              'school_name': 'ZP School, Wagholi',
              'expires_in': 3600,
            });
          }
          if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
          if (r.path == '/auth/school/get_class_roster') return ok({'roster': []});
          return ok({
            'results': [
              {'student_id': 'S9', 'display_name': 'Priya'},
            ],
            'found_via': 'school_search',
          });
        });
        final container = await containerWithClassAndRoster(
          [],
          overrideAdapter: adapter,
        );
        addTearDown(container.dispose);
        await pump(tester, container);

        await tester.enterText(find.byType(TextField), 'Priya');
        await tester.pump();
        await tester.tap(find.textContaining('Join'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Priya'));
        await tester.pumpAndSettle();

        expect(find.text('CONFIRM SCREEN'), findsOneWidget);
      },
    );

    testWidgets('the "Join as new student" link is still present post-search', (
      tester,
    ) async {
      final adapter = FakeWorkerAdapter((r) {
        if (r.path == '/auth/school/resolve') {
          return ok({
            'school_token': 'tok',
            'school_name': 'ZP School, Wagholi',
            'expires_in': 3600,
          });
        }
        if (r.path == '/auth/school/find_class_by_code') return ok(classJson());
        if (r.path == '/auth/school/get_class_roster') return ok({'roster': []});
        return ok({'results': [], 'found_via': 'school_search'});
      });
      final container = await containerWithClassAndRoster(
        [],
        overrideAdapter: adapter,
      );
      addTearDown(container.dispose);
      await pump(tester, container);

      await tester.enterText(find.byType(TextField), 'Nobody');
      await tester.pump();
      await tester.tap(find.textContaining('Join'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Join'), findsOneWidget);
    });
  });

  group('query changes mid-flow', () {
    testWidgets('typing after a pick clears the picked visual state', (
      tester,
    ) async {
      final container = await containerWithClassAndRoster([
        {'student_id': 'S1', 'name1': 'Zaara Khan'},
      ]);
      addTearDown(container.dispose);
      await pump(tester, container);

      await tester.enterText(find.byType(TextField), 'Za');
      await tester.pump();
      await tester.tap(find.text('Zaara Khan'));
      await tester.pump();
      expect(find.text('Selected'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Zax');
      await tester.pump();
      expect(find.text('Selected'), findsNothing);
    });
  });

  group('"Wrong school? Use a different code"', () {
    testWidgets(
      'calls forgetSchool() then pops (not context.go)',
      (tester) async {
        final container = await containerWithClassAndRoster([
          {'student_id': 'S1', 'name1': 'Asha'},
        ]);
        addTearDown(container.dispose);

        tester.view.physicalSize = const Size(375, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        final router = GoRouter(
          initialLocation: '/before',
          routes: [
            GoRoute(
              path: '/before',
              builder: (_, _) => const Text('BEFORE PAGE'),
            ),
            GoRoute(
              path: AppRoutes.schoolNameSearch,
              builder: (_, _) => const SchoolNameSearchScreen(),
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
        router.push(AppRoutes.schoolNameSearch);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Wrong school? Use a different code'));
        await tester.pumpAndSettle();

        expect(find.text('BEFORE PAGE'), findsOneWidget);
        final repo = await container.read(schoolAuthRepositoryProvider.future);
        expect(await repo.restoreSession(), isNull);
      },
    );
  });

  group('static hints', () {
    testWidgets('schoolNameHint and schoolTypeAtLeastTwoLetters always render', (
      tester,
    ) async {
      final container = await containerWithClassAndRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      addTearDown(container.dispose);
      await pump(tester, container);
      expect(find.text('Your first name'), findsOneWidget);
      expect(find.text('Type at least 2 letters'), findsOneWidget);
    });
  });

  group('error banner precedence', () {
    testWidgets('local error takes precedence over flow.error', (
      tester,
    ) async {
      final container = await containerWithClassAndRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      addTearDown(container.dispose);
      await pump(tester, container);

      await tester.tap(find.textContaining('Join')); // empty name -> local error
      await tester.pumpAndSettle();
      expect(find.byType(SchoolErrorBanner), findsOneWidget);
    });
  });
}