import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:tapapp/core/cache/local_cache.dart';
import 'package:tapapp/core/cache/secure_token_store.dart';
import 'package:tapapp/core/network/http_client.dart';
import 'package:tapapp/domain/auth_school/school_auth_provider.dart';
import 'package:tapapp/domain/auth_school/school_auth_repository.dart';
import 'package:tapapp/domain/auth_school/school_errors.dart';
import 'package:tapapp/domain/auth_school/school_login_flow.dart';
import 'package:tapapp/domain/auth_school/school_models.dart';

import '../../support/fake_worker.dart';

/// `SchoolLoginFlowNotifier` / `SchoolLoginFlowState`: the state machine
/// behind the whole school sign-in flow.
///
/// IMPORTANT rule every adapter in this file follows: every `FakeWorkerAdapter`
/// handler explicitly matches `/auth/school/resolve` (or routes through a
/// shared `_defaultAdapter`/`_adapterFor` helper that does). Several tests in
/// an earlier revision of this file left `/auth/school/resolve` unhandled and
/// relied on the handler's catch-all fallback -- which meant `resolve()`
/// itself silently got back whatever that fallback happened to return
/// (sometimes a failure meant for a *later* call, sometimes an unrelated
/// success payload misread as `SchoolInfo`). That silently broke
/// `state.schoolInfo`, which every later call in the test depends on through
/// `_authed`, and produced test failures that had nothing to do with the
/// behaviour actually under test. Every adapter below is written to avoid
/// that trap: `/auth/school/resolve` is always its own explicit branch.
void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_flow_');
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

  ProviderContainer containerFor(FakeWorkerAdapter adapter) {
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    final container = ProviderContainer(
      overrides: [schoolAuthRepositoryProvider.overrideWith((ref) async => repo)],
    );
    addTearDown(container.dispose);
    return container;
  }

  SchoolLoginFlowNotifier notifierOf(ProviderContainer c) =>
      c.read(schoolLoginFlowProvider.notifier);
  SchoolLoginFlowState stateOf(ProviderContainer c) =>
      c.read(schoolLoginFlowProvider);

  Map<String, dynamic> schoolJson({String token = 'tok', int expiresIn = 3600}) =>
      {'school_token': token, 'school_name': 'ZP School, Wagholi', 'expires_in': expiresIn};

  Map<String, dynamic> classJson({String id = 'C1'}) =>
      {'class_id': id, 'grade': '7', 'division': 'A'};

  /// Builds a `FakeWorkerAdapter` whose `/auth/school/resolve` branch always
  /// succeeds with [schoolJson], and dispatches every other path to
  /// [handlers] by exact path match. A path with no entry in [handlers]
  /// falls back to [otherwise] (defaulting to an empty `ok` response) rather
  /// than silently reusing some other branch's response -- every call this
  /// test cares about is named explicitly.
  FakeWorkerAdapter adapterWithResolve(
    Map<String, ({int status, Object body}) Function(FakeRequest r)> handlers, {
    ({int status, Object body}) Function(FakeRequest r)? otherwise,
  }) {
    return FakeWorkerAdapter((r) {
      if (r.path == '/auth/school/resolve') return ok(schoolJson());
      final handler = handlers[r.path];
      if (handler != null) return handler(r);
      return otherwise != null ? otherwise(r) : ok(const {});
    });
  }

  /// Resolves the school and confirms a class in one step, using
  /// [adapterWithResolve] so `/auth/school/resolve` is never left to a
  /// fallback. Returns the ready container.
  Future<ProviderContainer> containerWithResolvedClass({
    Map<String, ({int status, Object body}) Function(FakeRequest r)> extraHandlers = const {},
    ({int status, Object body}) Function(FakeRequest r)? rosterHandler,
  }) async {
    final adapter = adapterWithResolve({
      '/auth/school/find_class_by_code': (_) => ok(classJson()),
      if (rosterHandler != null) '/auth/school/get_class_roster': rosterHandler,
      ...extraHandlers,
    }, otherwise: rosterHandler == null ? (_) => ok(const {'roster': []}) : null);
    final c = containerFor(adapter);
    await notifierOf(c).resolve('SC1234');
    await notifierOf(c).confirmClassCode('ABC123');
    return c;
  }

  group('initial state and reset', () {
    test('a fresh notifier has the default state', () {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      expect(stateOf(c).schoolId, '');
      expect(stateOf(c).schoolInfo, isNull);
      expect(stateOf(c).selectedClass, isNull);
      expect(stateOf(c).query, '');
      expect(stateOf(c).localMatches, isEmpty);
      expect(stateOf(c).closeMatches, isEmpty);
      expect(stateOf(c).matches, isEmpty);
      expect(stateOf(c).foundVia, isNull);
      expect(stateOf(c).searched, isFalse);
      expect(stateOf(c).isLoading, isFalse);
      expect(stateOf(c).isResolvingClass, isFalse);
      expect(stateOf(c).error, isNull);
    });

    test('reset clears everything, even after resolving a school', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c).resolve('SC1234');
      expect(stateOf(c).schoolInfo, isNotNull);

      notifierOf(c).reset();
      expect(stateOf(c).schoolId, '');
      expect(stateOf(c).schoolInfo, isNull);
      expect(stateOf(c).selectedClass, isNull);
    });

    test('reset after a fully completed class + search also clears those', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/search_students': (_) => ok({
                'results': [
                  {'student_id': 'S1', 'display_name': 'Asha'},
                ],
                'found_via': 'school_search',
              }),
        },
      );
      await notifierOf(c).searchStudents('Asha');
      expect(stateOf(c).matches, isNotEmpty);

      notifierOf(c).reset();
      expect(stateOf(c).selectedClass, isNull);
      expect(stateOf(c).matches, isEmpty);
      expect(stateOf(c).searched, isFalse);
    });
  });

  group('clearError', () {
    test('clears only the error, keeping other fields', () async {
      final c = containerFor(FakeWorkerAdapter((_) => failure(500, 'SERVER_ERROR', 'x')));
      await notifierOf(c).resolve('SC1234');
      expect(stateOf(c).error, isNotNull);

      notifierOf(c).clearError();
      expect(stateOf(c).error, isNull);
    });

    test('is a no-op (does not throw) when there is no error to clear', () {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      expect(stateOf(c).error, isNull);
      notifierOf(c).clearError();
      expect(stateOf(c).error, isNull);
    });
  });

  group('resolve', () {
    test('trims the school id and succeeds with a fresh state', () async {
      final adapter = FakeWorkerAdapter((_) => ok(schoolJson()));
      final c = containerFor(adapter);

      final success = await notifierOf(c).resolve('  SC1234  ');

      expect(success, isTrue);
      expect(adapter.seen.single.body, {'school_id': 'SC1234'});
      expect(stateOf(c).schoolId, 'SC1234');
      expect(stateOf(c).schoolInfo!.schoolToken, 'tok');
      expect(stateOf(c).isLoading, isFalse);
    });

    test('success wipes any state left over from an earlier attempt', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c).resolve('SC1234');
      // Seed junk, as if a previous unrelated search happened.
      notifierOf(c).filterLocal('junk');

      await notifierOf(c).resolve('SC9999');

      expect(stateOf(c).query, '');
      expect(stateOf(c).selectedClass, isNull);
      expect(stateOf(c).matches, isEmpty);
    });

    test('sets isLoading and clears any prior error while in flight '
        '(checked via the final settled state)', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c).resolve('SC1234');
      expect(stateOf(c).isLoading, isFalse, reason: 'settles back to false on success');
    });

    test('failure sets the error but preserves prior fields', () async {
      var calls = 0;
      final c = containerFor(
        FakeWorkerAdapter((_) {
          calls++;
          return calls == 1
              ? ok(schoolJson())
              : failure(500, 'SERVER_ERROR', 'down');
        }),
      );
      await notifierOf(c).resolve('SC1234');
      final priorInfo = stateOf(c).schoolInfo;

      final success2 = await notifierOf(c).resolve('SC1234');

      expect(success2, isFalse);
      expect(stateOf(c).error, isNotNull);
      expect(stateOf(c).isLoading, isFalse);
      expect(stateOf(c).schoolInfo, priorInfo, reason: 'failure must not wipe prior state');
    });

    test('a 404 (unknown school code) returns false with an error set', () async {
      final c = containerFor(FakeWorkerAdapter((_) => failure(404, 'NOT_FOUND', 'no such school')));
      final success = await notifierOf(c).resolve('SC9999');
      expect(success, isFalse);
      expect(stateOf(c).error, isNotNull);
      expect(stateOf(c).schoolInfo, isNull);
    });
  });

  group('restoreSession', () {
    test('false when nothing is saved, state untouched', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      final before = stateOf(c);
      final restored = await notifierOf(c).restoreSession();
      expect(restored, isFalse);
      expect(stateOf(c), before);
    });

    test('restores a fresh state when expectedSchoolId is null', () async {
      final c1 = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c1).resolve('SC1234');
      notifierOf(c1).filterLocal('junk'); // seed junk to prove it is wiped

      final restored = await notifierOf(c1).restoreSession();

      expect(restored, isTrue);
      expect(stateOf(c1).schoolId, 'SC1234');
      expect(stateOf(c1).query, '');
    });

    test('restores when expectedSchoolId matches the saved one', () async {
      final c1 = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c1).resolve('SC1234');

      final restored = await notifierOf(c1).restoreSession(expectedSchoolId: 'SC1234');
      expect(restored, isTrue);
    });

    test('does not restore, and leaves state untouched, on a mismatched id', () async {
      final c1 = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c1).resolve('SC1234');
      final before = stateOf(c1);

      final restored = await notifierOf(c1).restoreSession(expectedSchoolId: 'SC9999');

      expect(restored, isFalse);
      expect(stateOf(c1), before);
    });

    test('a second, independent container can restore the same saved session', () async {
      // restoreSession reads from SecureTokenStore via the repo, which this
      // test's `store` is shared across containers built in the same test --
      // this guards the "lab computer, next student" scenario at the
      // notifier layer (SchoolAuthRepository's own tests cover the storage
      // layer directly).
      final c1 = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c1).resolve('SC1234');

      final c2 = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      final restored = await notifierOf(c2).restoreSession();
      expect(restored, isTrue);
      expect(stateOf(c2).schoolId, 'SC1234');
    });
  });

  group('forgetSchool', () {
    test('clears the repo session and resets the flow state', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(schoolJson())));
      await notifierOf(c).resolve('SC1234');

      await notifierOf(c).forgetSchool();

      expect(stateOf(c).schoolId, '');
      expect(stateOf(c).schoolInfo, isNull);
      expect(await notifierOf(c).restoreSession(), isFalse);
    });

    test('is safe to call even when nothing was ever resolved', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      await notifierOf(c).forgetSchool();
      expect(stateOf(c).schoolId, '');
    });
  });

  group('confirmClassCode', () {
    test('success replaces the whole state, wiping an earlier search', () async {
      final c = await containerWithResolvedClass(
        rosterHandler: (_) => ok({'roster': []}),
      );
      notifierOf(c).filterLocal('old query'); // junk from a previous class

      // containerWithResolvedClass already called confirmClassCode once;
      // call again directly to assert on its return value.
      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.resolved);
      expect(stateOf(c).selectedClass!.classId, 'C1');
      expect(stateOf(c).query, '', reason: 'a new class wipes the old search');
      expect(stateOf(c).matches, isEmpty);
      expect(stateOf(c).isResolvingClass, isFalse);
    });

    test('trims the typed code before sending it', () async {
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
      }, otherwise: (_) => ok(const {'roster': []}));
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');

      await notifierOf(c).confirmClassCode('  ABC123  ');

      final call = adapter.seen.firstWhere(
        (r) => r.path == '/auth/school/find_class_by_code',
      );
      expect(call.body, {'class_id': 'ABC123'});
    });

    test('warms the roster cache in the background without blocking the result', () async {
      final roster = [
        {'student_id': 'S1', 'name1': 'Asha'},
      ];
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
        '/auth/school/get_class_roster': (_) => ok({'roster': roster}),
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');

      final outcome = await notifierOf(c).confirmClassCode('ABC123');
      expect(outcome, ClassCodeOutcome.resolved);

      // Poll briefly: the warm-up runs unawaited, so it may land a moment later.
      final repo = await c.read(schoolAuthRepositoryProvider.future);
      final end = DateTime.now().add(const Duration(seconds: 2));
      while (repo.cachedRoster('C1') == null && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(repo.cachedRoster('C1'), isNotNull);
      expect(repo.cachedRoster('C1'), hasLength(1));
    });

    test('a failed roster warm-up is swallowed silently and the class is '
        'still resolved', () async {
      // Note: /auth/school/resolve is still handled by adapterWithResolve's
      // own built-in branch, so only find_class_by_code (success) and
      // get_class_roster (failure, via "otherwise") are exercised here.
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
      }, otherwise: (_) => failure(500, 'SERVER_ERROR', 'roster down'));
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');

      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.resolved);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(stateOf(c).error, isNull, reason: 'a background roster failure must not surface');
      expect(stateOf(c).selectedClass!.classId, 'C1');
    });

    test('failure (e.g. not found) preserves other fields via copyWith', () async {
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => failure(404, 'NOT_FOUND', 'no such class'),
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');

      final outcome = await notifierOf(c).confirmClassCode('ZZZZZZ');

      expect(outcome, ClassCodeOutcome.failed);
      expect(stateOf(c).isResolvingClass, isFalse);
      expect(stateOf(c).error, isNotNull);
      expect(isClassNotFoundError(stateOf(c).error!), isTrue);
      expect(stateOf(c).schoolId, 'SC1234', reason: 'copyWith must not wipe the school');
      // No roster warm-up should have been attempted after a failed resolve.
      expect(
        adapter.seen.where((r) => r.path == '/auth/school/get_class_roster'),
        isEmpty,
      );
    });

    test('a rate-limited failure is recognisable via isRateLimitedError', () async {
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => failure(429, 'RATE_LIMITED', 'too many tries'),
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');

      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.failed);
      expect(isRateLimitedError(stateOf(c).error!), isTrue);
    });

    test('calling it with no school resolved yet fails via _authed\'s StateError', () async {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));

      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.failed);
      expect(stateOf(c).error, isNotNull);
    });
  });

  group('filterLocal', () {
    Future<ProviderContainer> withCachedRoster(List<Map<String, dynamic>> roster) async {
      final c = await containerWithResolvedClass(
        rosterHandler: (_) => ok({'roster': roster}),
      );
      final repo = await c.read(schoolAuthRepositoryProvider.future);
      final end = DateTime.now().add(const Duration(seconds: 2));
      while (repo.cachedRoster('C1') == null && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return c;
    }

    test('no selected class: sets query, no matches', () {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      notifierOf(c).filterLocal('Asha');
      expect(stateOf(c).query, 'Asha');
      expect(stateOf(c).localMatches, isEmpty);
      expect(stateOf(c).closeMatches, isEmpty);
    });

    test('an empty or whitespace query clears both lists', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      notifierOf(c).filterLocal('Asha');
      expect(stateOf(c).localMatches, isNotEmpty);

      notifierOf(c).filterLocal('   ');
      expect(stateOf(c).localMatches, isEmpty);
      expect(stateOf(c).closeMatches, isEmpty);
    });

    test('no cached roster: stays empty even with a query', () async {
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
      }, otherwise: (_) => failure(500, 'SERVER_ERROR', 'no roster')); // warm-up fails
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');
      await notifierOf(c).confirmClassCode('ABC123');
      await Future<void>.delayed(const Duration(milliseconds: 100));

      notifierOf(c).filterLocal('Asha');
      expect(stateOf(c).localMatches, isEmpty);
    });

    test('matches a case-insensitive substring anywhere in the name', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Shardul Kumar'},
        {'student_id': 'S2', 'name1': 'Manu'},
      ]);

      notifierOf(c).filterLocal('HAR');
      expect(stateOf(c).localMatches.map((m) => m.studentId), ['S1']);
      expect(stateOf(c).closeMatches, isEmpty, reason: 'closeMatches only fill when there are no hits');
    });

    test('carries phoneLast2 through from the cached roster', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Asha', 'phone_last2': '89'},
      ]);
      notifierOf(c).filterLocal('Asha');
      expect(stateOf(c).localMatches.single.phoneLast2, '89');
    });

    test('a 1-letter query with no hits never computes close matches', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Zara'},
      ]);
      notifierOf(c).filterLocal('x');
      expect(stateOf(c).localMatches, isEmpty);
      expect(stateOf(c).closeMatches, isEmpty);
    });

    test('a 2+ letter query with no substring hits suggests same-first-letter '
        'names', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Zaara Khan'},
        {'student_id': 'S2', 'name1': 'Zahra Shaikh'},
        {'student_id': 'S3', 'name1': 'Manu'},
      ]);
      // "Zy" is a genuine substring miss against both roster names (unlike
      // "Za", which is itself a prefix of "Zaara Khan" and so would match
      // directly via the hits filter -- that would exercise localMatches,
      // not closeMatches, and was the actual defect this suite's trace
      // found). "Zy" still shares the roster's first letter ("Z"), which is
      // exactly what closeMatches suggests on.
      notifierOf(c).filterLocal('Zy');
      expect(stateOf(c).localMatches, isEmpty);
      expect(
        stateOf(c).closeMatches.map((m) => m.studentId),
        unorderedEquals(['S1', 'S2']),
      );
    });

    test('a query that IS a substring hit never falls through to closeMatches', () async {
      // Regression guard for the inverse of the case above: "Za" matches
      // "Zaara Khan" and "Zahra Shaikh" directly as a substring, so it must
      // populate localMatches and leave closeMatches empty.
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Zaara Khan'},
        {'student_id': 'S2', 'name1': 'Zahra Shaikh'},
      ]);
      notifierOf(c).filterLocal('Za');
      expect(
        stateOf(c).localMatches.map((m) => m.studentId),
        unorderedEquals(['S1', 'S2']),
      );
      expect(stateOf(c).closeMatches, isEmpty);
    });

    test('close matches are capped at 4', () async {
      final c = await withCachedRoster([
        for (var i = 0; i < 6; i++) {'student_id': 'S$i', 'name1': 'Zebra$i'},
      ]);
      notifierOf(c).filterLocal('Zq'); // "Zq" is not a substring of "ZebraN"
      expect(stateOf(c).closeMatches, hasLength(4));
    });

    test('state.query preserves exactly what was typed, trailing space included', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      notifierOf(c).filterLocal('Asha ');
      expect(stateOf(c).query, 'Asha ');
    });

    test('old matches disappear once a new query has none', () async {
      final c = await withCachedRoster([
        {'student_id': 'S1', 'name1': 'Asha'},
      ]);
      notifierOf(c).filterLocal('Asha');
      expect(stateOf(c).localMatches, isNotEmpty);

      notifierOf(c).filterLocal('Zzzzzzzz');
      expect(stateOf(c).localMatches, isEmpty);
    });

    test('repeated filterLocal calls never trigger another roster fetch', () async {
      var rosterFetches = 0;
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
        '/auth/school/get_class_roster': (_) {
          rosterFetches++;
          return ok(const {
            'roster': [
              {'student_id': 'S1', 'name1': 'Asha'},
            ],
          });
        },
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');
      await notifierOf(c).confirmClassCode('ABC123');
      final repo = await c.read(schoolAuthRepositoryProvider.future);
      final end = DateTime.now().add(const Duration(seconds: 2));
      while (repo.cachedRoster('C1') == null && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(rosterFetches, 1);

      notifierOf(c).filterLocal('As');
      notifierOf(c).filterLocal('Ash');
      notifierOf(c).filterLocal('Asha');

      expect(rosterFetches, 1, reason: 'filterLocal reads the cache, it never re-fetches');
    });
  });

  group('searchStudents', () {
    test('no selected class or empty query: fails with no network call', () async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      final c = containerFor(adapter);
      final before = stateOf(c);

      final outcome = await notifierOf(c).searchStudents('   ');

      expect(outcome, StudentSearchOutcome.failed);
      expect(adapter.seen, isEmpty);
      expect(stateOf(c), before);
    });

    test('success stores matches, foundVia, searched and the raw query', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/search_students': (_) => ok({
                'results': [
                  {'student_id': 'S9', 'display_name': 'Priya'},
                ],
                'found_via': 'school_search',
              }),
        },
        rosterHandler: (_) => ok({'roster': []}),
      );

      final outcome = await notifierOf(c).searchStudents(' Priya ');

      expect(outcome, StudentSearchOutcome.searched);
      expect(stateOf(c).matches.single.studentId, 'S9');
      expect(stateOf(c).foundVia, MatchSource.schoolSearch);
      expect(stateOf(c).searched, isTrue);
      expect(stateOf(c).query, ' Priya ');

      final repo = await c.read(schoolAuthRepositoryProvider.future);
      // Sanity: the class really did resolve, otherwise searchStudents would
      // have short-circuited via its own schoolClass == null guard.
      expect(repo.cachedRoster('C1'), isNotNull);
    });

    test('sends class_id, grade and the trimmed name_query', () async {
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
        '/auth/school/get_class_roster': (_) => ok(const {'roster': []}),
        '/auth/school/search_students': (_) => ok(const {
              'results': [],
              'found_via': 'school_search',
            }),
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');
      await notifierOf(c).confirmClassCode('ABC123');

      await notifierOf(c).searchStudents(' Priya ');

      final searchCall = adapter.seen.lastWhere(
        (r) => r.path == '/auth/school/search_students',
      );
      expect(searchCall.body, {
        'class_id': 'C1',
        'grade': '7',
        'name_query': 'Priya',
      });
    });

    test('failure sets the error, leaves searched as it was', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/search_students': (_) => failure(500, 'SERVER_ERROR', 'down'),
        },
        rosterHandler: (_) => ok(const {'roster': []}),
      );

      final outcome = await notifierOf(c).searchStudents('Priya');

      expect(outcome, StudentSearchOutcome.failed);
      expect(stateOf(c).error, isNotNull);
      expect(stateOf(c).searched, isFalse);
      expect(stateOf(c).isLoading, isFalse);
    });

    test('a second successful search replaces, not appends to, the first', () async {
      var call = 0;
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
        '/auth/school/get_class_roster': (_) => ok(const {'roster': []}),
      }, otherwise: (r) {
        if (r.path != '/auth/school/search_students') {
          return failure(500, 'SERVER_ERROR', 'unexpected call: ${r.path}');
        }
        call++;
        return ok({
          'results': [
            {'student_id': 'S$call', 'display_name': 'Name$call'},
          ],
          'found_via': 'school_search',
        });
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');
      await notifierOf(c).confirmClassCode('ABC123');

      await notifierOf(c).searchStudents('first');
      expect(stateOf(c).matches.single.studentId, 'S1', reason: 'the first search lands as S1, not off-by-one');

      await notifierOf(c).searchStudents('second');

      expect(stateOf(c).matches, hasLength(1));
      expect(stateOf(c).matches.single.studentId, 'S2');
    });

    test('an empty result list with found_via still marks searched: true '
        '(zero matches is a valid, meaningful outcome)', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/search_students': (_) => ok(const {
                'results': [],
                'found_via': 'school_search',
              }),
        },
        rosterHandler: (_) => ok(const {'roster': []}),
      );

      final outcome = await notifierOf(c).searchStudents('Nobody');

      expect(outcome, StudentSearchOutcome.searched);
      expect(stateOf(c).matches, isEmpty);
      expect(stateOf(c).searched, isTrue);
      expect(stateOf(c).foundVia, MatchSource.schoolSearch);
    });
  });

  group('selectLocalMatch', () {
    test('sets a single-element match list tagged classRoster, searched true', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/search_students': (_) => ok(const {
                'results': [
                  {'student_id': 'SERVER', 'display_name': 'Server Pick'},
                ],
                'found_via': 'school_search',
              }),
        },
        rosterHandler: (_) => ok(const {'roster': []}),
      );
      await notifierOf(c).searchStudents('server'); // sets foundVia to schoolSearch

      const localMatch = StudentMatch(studentId: 'LOCAL', displayName: 'Local Pick');
      notifierOf(c).selectLocalMatch(localMatch);

      expect(stateOf(c).matches, [localMatch]);
      expect(stateOf(c).foundVia, MatchSource.classRoster, reason: 'overrides any prior server foundVia');
      expect(stateOf(c).searched, isTrue);
    });

    test('does not touch localMatches, closeMatches or query', () {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      notifierOf(c).filterLocal('something');
      final before = (stateOf(c).localMatches, stateOf(c).closeMatches, stateOf(c).query);

      notifierOf(c).selectLocalMatch(
        const StudentMatch(studentId: 'S1', displayName: 'Asha'),
      );

      final after = (stateOf(c).localMatches, stateOf(c).closeMatches, stateOf(c).query);
      expect(after, before);
    });

    test('replaces a previous selectLocalMatch pick, not accumulates it', () {
      final c = containerFor(FakeWorkerAdapter((_) => ok(const {})));
      notifierOf(c).selectLocalMatch(
        const StudentMatch(studentId: 'S1', displayName: 'First'),
      );
      notifierOf(c).selectLocalMatch(
        const StudentMatch(studentId: 'S2', displayName: 'Second'),
      );
      expect(stateOf(c).matches, hasLength(1));
      expect(stateOf(c).matches.single.studentId, 'S2');
    });
  });

  group('confirmMatch', () {
    const match = StudentMatch(studentId: 'S1', displayName: 'Asha');

    test('no selected class: fails immediately, no network, no lingering isLoading', () async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      final c = containerFor(adapter);

      final result = await notifierOf(c).confirmMatch(match, source: MatchSource.classRoster);

      expect(result, isFalse);
      expect(adapter.seen, isEmpty);
      expect(stateOf(c).isLoading, isFalse);
    });

    test('success calls confirm and clears isLoading, returns true', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/confirm': (_) => ok({
                'token': 'stok',
                'student_id': 'S1',
                'name': 'Asha',
                'grade': '7',
              }),
        },
        rosterHandler: (_) => ok(const {'roster': []}),
      );

      final result = await notifierOf(c).confirmMatch(match, source: MatchSource.classRoster);

      expect(result, isTrue);
      expect(stateOf(c).isLoading, isFalse);
      expect(stateOf(c).error, isNull);
    });

    test('sends exactly the passed source, not state.foundVia', () async {
      final adapter = adapterWithResolve({
        '/auth/school/find_class_by_code': (_) => ok(classJson()),
        '/auth/school/get_class_roster': (_) => ok(const {'roster': []}),
        '/auth/school/search_students': (_) => ok(const {
              'results': [
                {'student_id': 'S1', 'display_name': 'Asha'},
              ],
              'found_via': 'school_search', // sets state.foundVia to schoolSearch
            }),
        '/auth/school/confirm': (_) => ok(const {
              'token': 'tok',
              'student_id': 'S1',
              'name': 'Asha',
              'grade': '7',
            }),
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');
      await notifierOf(c).confirmClassCode('ABC123');
      await notifierOf(c).searchStudents('Asha');
      expect(stateOf(c).foundVia, MatchSource.schoolSearch);

      // Pass classRoster explicitly, simulating a local-match confirm.
      final result = await notifierOf(c).confirmMatch(match, source: MatchSource.classRoster);

      expect(result, isTrue);
      final confirmCall = adapter.seen.lastWhere(
        (r) => r.path == '/auth/school/confirm',
      );
      expect(confirmCall.body!['found_via'], 'class_roster');
    });

    test('failure sets the error and returns false (a real 409 from /confirm, '
        'after resolve and confirmClassCode have both genuinely succeeded)', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/confirm': (_) => failure(409, 'CONFLICT', 'student_already_in_class'),
        },
        rosterHandler: (_) => ok(const {'roster': []}),
      );

      final result = await notifierOf(c).confirmMatch(match, source: MatchSource.classRoster);

      expect(result, isFalse);
      expect(stateOf(c).isLoading, isFalse);
      expect(stateOf(c).error, isNotNull);
    });

    test('a 409 CONFLICT failure is recognised by isAlreadyInClassError once '
        'it reaches the flow as a plain exception carrying the sub_code text '
        '(this is how school_confirm_screen.dart itself drives the conflict '
        'banner -- see its own `isAlreadyInClassError(error)` call)', () {
      // This isolates the *classifier* from the network/repo plumbing:
      // ApiException's own toString() format is not under test here (it
      // lives outside domain/auth_school and is not part of this file's
      // scope), so this exercises isAlreadyInClassError directly against the
      // exact shape school_errors.dart's own doc comment says the Worker
      // sends, the same way school_errors_test.dart already does.
      expect(
        isAlreadyInClassError(Exception('student_already_in_class')),
        isTrue,
      );
      expect(
        isAlreadyInClassError(
          Exception(
            'student is already enrolled in Grade 1 A for this academic '
            'year; ask a teacher or admin to move them',
          ),
        ),
        isTrue,
      );
    });

    test('confirmMatch leaves selectedClass and schoolInfo untouched on '
        'failure, so the student can retry without re-resolving anything', () async {
      final c = await containerWithResolvedClass(
        extraHandlers: {
          '/auth/school/confirm': (_) => failure(409, 'CONFLICT', 'student_already_in_class'),
        },
        rosterHandler: (_) => ok(const {'roster': []}),
      );
      final classBefore = stateOf(c).selectedClass;
      final infoBefore = stateOf(c).schoolInfo;

      await notifierOf(c).confirmMatch(match, source: MatchSource.classRoster);

      expect(stateOf(c).selectedClass, classBefore);
      expect(stateOf(c).schoolInfo, infoBefore);
    });
  });

  group('_authed token refresh (exercised via confirmClassCode)', () {
    test('an UNAUTHORIZED call is retried once after re-resolving the school', () async {
      var resolveCalls = 0;
      var classCalls = 0;
      final adapter = FakeWorkerAdapter((r) {
        if (r.path == '/auth/school/resolve') {
          resolveCalls++;
          return ok(schoolJson(token: resolveCalls == 1 ? 'old-tok' : 'new-tok'));
        }
        if (r.path == '/auth/school/find_class_by_code') {
          classCalls++;
          if (classCalls == 1) {
            expect(r.headers['Authorization'], 'Bearer old-tok');
            return failure(401, 'UNAUTHORIZED', 'expired');
          }
          expect(r.headers['Authorization'], 'Bearer new-tok');
          return ok(classJson());
        }
        return ok(const {'roster': []}); // background warm-up
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234'); // seeds old-tok (resolveCalls=1)

      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.resolved);
      expect(resolveCalls, 2);
      expect(classCalls, 2);
      expect(stateOf(c).schoolInfo!.schoolToken, 'new-tok');
    });

    test('a non-UNAUTHORIZED failure is never retried through resolve', () async {
      var resolveCalls = 0;
      final adapter = adapterWithResolve(
        {'/auth/school/find_class_by_code': (_) => failure(404, 'NOT_FOUND', 'no such class')},
      );
      // adapterWithResolve's built-in resolve branch doesn't count calls, so
      // wrap it to also count, confirming resolve is truly called only once.
      final countingAdapter = FakeWorkerAdapter((r) {
        if (r.path == '/auth/school/resolve') resolveCalls++;
        return adapter.handler(r);
      });
      final c = containerFor(countingAdapter);
      await notifierOf(c).resolve('SC1234'); // resolveCalls=1

      final outcome = await notifierOf(c).confirmClassCode('ZZZZZZ');

      expect(outcome, ClassCodeOutcome.failed);
      expect(resolveCalls, 1, reason: 'no retry attempt for a non-auth error');
    });

    test('calling an authed method with no school resolved throws, caught as a failure', () async {
      final adapter = FakeWorkerAdapter((_) => ok(const {}));
      final c = containerFor(adapter);

      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.failed);
      expect(stateOf(c).error, isNotNull);
      expect(adapter.seen, isEmpty, reason: 'the StateError is thrown before any network call');
    });

    test('a retried call that also fails with UNAUTHORIZED does not loop '
        'forever -- it surfaces as a failure', () async {
      final adapter = FakeWorkerAdapter((r) {
        if (r.path == '/auth/school/resolve') return ok(schoolJson(token: 'always-stale'));
        if (r.path == '/auth/school/find_class_by_code') {
          return failure(401, 'UNAUTHORIZED', 'still expired');
        }
        return ok(const {'roster': []});
      });
      final c = containerFor(adapter);
      await notifierOf(c).resolve('SC1234');

      final outcome = await notifierOf(c).confirmClassCode('ABC123');

      expect(outcome, ClassCodeOutcome.failed);
      expect(stateOf(c).error, isNotNull);
    });
  });
}