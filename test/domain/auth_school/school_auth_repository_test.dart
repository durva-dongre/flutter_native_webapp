import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:tapapp/core/cache/cache_keys.dart';
import 'package:tapapp/core/cache/local_cache.dart';
import 'package:tapapp/core/cache/secure_token_store.dart';
import 'package:tapapp/core/network/api_exception.dart';
import 'package:tapapp/core/network/http_client.dart';
import 'package:tapapp/domain/auth_school/school_auth_repository.dart';
import 'package:tapapp/domain/auth_school/school_models.dart';

import '../../support/fake_worker.dart';

void main() {
  late Directory dir;
  late Box<String> values;
  late Box<String> indexes;
  late LocalCache cache;
  late SecureTokenStore store;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('tap_school_auth_');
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

  SchoolAuthRepository repoFor(FakeWorkerAdapter adapter) => SchoolAuthRepository(
    HttpClient(store, dio: Dio()..httpClientAdapter = adapter),
    cache,
    store,
  );

  group('resolveSchool', () {
    test('trims the id and sends it as school_id', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'school_token': 'tok',
          'school_name': 'ZP School, Wagholi',
          'expires_in': 3600,
        }),
      );
      final info = await repoFor(adapter).resolveSchool('  SC1234  ');

      expect(adapter.seen.single.path, '/auth/school/resolve');
      expect(adapter.seen.single.body, {'school_id': 'SC1234'});
      expect(info.schoolToken, 'tok');
      expect(info.schoolName, 'ZP School, Wagholi');
    });

    test('saves a session that restoreSession can read back', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'school_token': 'tok',
          'school_name': 'ZP School, Wagholi',
          'expires_in': 3600,
        }),
      );
      final repo = repoFor(adapter);
      await repo.resolveSchool('SC1234');

      final session = await repo.restoreSession();
      expect(session, isNotNull);
      expect(session!.schoolId, 'SC1234');
      expect(session.info.schoolToken, 'tok');
      expect(session.info.schoolName, 'ZP School, Wagholi');
      expect(session.info.expiresIn, closeTo(3600, 5));
    });

    test('an expires_in of 0 falls back to the default 4 hour TTL', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'school_token': 'tok',
          'school_name': 'ZP School',
          'expires_in': 0,
        }),
      );
      final repo = repoFor(adapter);
      await repo.resolveSchool('SC1234');

      final session = await repo.restoreSession();
      expect(session!.info.expiresIn, closeTo(4 * 3600, 5));
    });

    test('a Worker failure saves nothing', () async {
      final adapter = FakeWorkerAdapter(
        (_) => failure(500, 'SERVER_ERROR', 'down'),
      );
      final repo = repoFor(adapter);
      await expectLater(
        repo.resolveSchool('SC1234'),
        throwsA(isA<ApiException>()),
      );
      expect(await repo.restoreSession(), isNull);
    });
  });

  group('findClassByCode', () {
    test('sends the class id and the bearer token', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({'class_id': 'C1', 'grade': '7', 'division': 'A'}),
      );
      final schoolClass = await repoFor(
        adapter,
      ).findClassByCode('school-tok', '  ABC123  ');

      final call = adapter.seen.single;
      expect(call.path, '/auth/school/find_class_by_code');
      expect(call.body, {'class_id': 'ABC123'});
      expect(call.headers['Authorization'], 'Bearer school-tok');
      expect(schoolClass.classId, 'C1');
      expect(schoolClass.grade, '7');
    });

    test('a not-found code throws', () async {
      final adapter = FakeWorkerAdapter(
        (_) => failure(404, 'NOT_FOUND', 'no such class'),
      );
      await expectLater(
        repoFor(adapter).findClassByCode('tok', 'ZZZZZZ'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
    });
  });

  group('getClassRoster / cachedRoster', () {
    test('fetches, parses, and caches the roster', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'roster': [
            {'student_id': 'S1', 'name1': 'Asha', 'phone_last2': '89'},
            {'student_id': 'S2', 'name1': 'Manu'},
          ],
        }),
      );
      final repo = repoFor(adapter);
      final roster = await repo.getClassRoster('tok', 'C1');

      final call = adapter.seen.single;
      expect(call.path, '/auth/school/get_class_roster');
      expect(call.body, {'class_id': 'C1'});
      expect(call.headers['Authorization'], 'Bearer tok');
      expect(roster.map((r) => r.studentId), ['S1', 'S2']);

      final cached = repo.cachedRoster('C1');
      expect(cached, isNotNull);
      expect(cached!.map((r) => r.studentId), ['S1', 'S2']);
    });

    test('an absent roster key is an empty list, and is still cached', () async {
      final adapter = FakeWorkerAdapter((_) => ok({}));
      final repo = repoFor(adapter);
      final roster = await repo.getClassRoster('tok', 'C1');
      expect(roster, isEmpty);
      expect(repo.cachedRoster('C1'), isNotNull);
      expect(repo.cachedRoster('C1'), isEmpty);
    });

    test('a non-Map roster row is skipped', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'roster': [
            {'student_id': 'S1', 'name1': 'Asha'},
            'garbage',
          ],
        }),
      );
      final roster = await repoFor(adapter).getClassRoster('tok', 'C1');
      expect(roster, hasLength(1));
    });

    test('cachedRoster is null before any fetch for that class', () {
      final adapter = FakeWorkerAdapter((_) => ok({}));
      expect(repoFor(adapter).cachedRoster('NEVER-FETCHED'), isNull);
    });

    test('each class keeps its own cached roster', () async {
      final adapter = FakeWorkerAdapter((r) {
        final classId = r.body!['class_id'];
        return ok({
          'roster': [
            {'student_id': classId, 'name1': 'Student of $classId'},
          ],
        });
      });
      final repo = repoFor(adapter);
      await repo.getClassRoster('tok', 'A');
      await repo.getClassRoster('tok', 'B');

      expect(repo.cachedRoster('A')!.single.studentId, 'A');
      expect(repo.cachedRoster('B')!.single.studentId, 'B');
    });

    test('cachedRoster never calls the network', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'roster': [
            {'student_id': 'S1', 'name1': 'Asha'},
          ],
        }),
      );
      final repo = repoFor(adapter);
      await repo.getClassRoster('tok', 'C1');
      final before = adapter.seen.length;
      repo.cachedRoster('C1');
      expect(
        adapter.seen.length,
        before,
        reason: 'cachedRoster must not call the Worker',
      );
    });
  });

  group('searchStudents', () {
    test('sends class_id, grade and a trimmed name_query', () async {
      final adapter = FakeWorkerAdapter(
        (_) => ok({
          'results': [
            {'student_id': 'S1', 'display_name': 'Zara Khan'},
          ],
          'found_via': 'school_search',
        }),
      );
      final result = await repoFor(adapter).searchStudents(
        schoolToken: 'tok',
        classId: 'C1',
        grade: '7',
        nameQuery: '  Zara  ',
      );

      final call = adapter.seen.single;
      expect(call.path, '/auth/school/search_students');
      expect(call.body, {'class_id': 'C1', 'grade': '7', 'name_query': 'Zara'});
      expect(call.headers['Authorization'], 'Bearer tok');
      expect(result.matches.single.displayName, 'Zara Khan');
      expect(result.foundVia, MatchSource.schoolSearch);
    });
  });

  group('confirm', () {
    Map<String, dynamic> loginJson() => {
      'token': 'student-tok',
      'student_id': 'S1',
      'name': 'Asha',
      'grade': '5',
      'points': 10,
    };

    test('sends found_via as the server wire value, for both sources', () async {
      for (final source in MatchSource.values) {
        final adapter = FakeWorkerAdapter((_) => ok(loginJson()));
        await repoFor(adapter).confirm(
          schoolToken: 'tok',
          classId: 'C1',
          studentId: 'S1',
          foundVia: source,
        );
        final call = adapter.seen.single;
        expect(call.path, '/auth/school/confirm');
        expect(call.body!['found_via'], source.toJson());
        expect(call.headers['Authorization'], 'Bearer tok');
      }
    });

    test('activates the signed-in student: replaces any old session', () async {
      // An old sign-in from a previous student on this device.
      await store.saveStudentSession(
        phoneToken: 'phone-tok',
        studentTokens: {'OLD': 'old-tok'},
        activeStudentId: 'OLD',
      );

      final adapter = FakeWorkerAdapter((_) => ok(loginJson()));
      await repoFor(adapter).confirm(
        schoolToken: 'tok',
        classId: 'C1',
        studentId: 'S1',
        foundVia: MatchSource.classRoster,
      );

      expect(
        await store.readPhoneToken(),
        isNull,
        reason: 'cleared with the old session',
      );
      expect(await store.readStudentToken('OLD'), isNull);
      expect(await store.readStudentToken('S1'), 'student-tok');
      expect(await store.readActiveStudentId(), 'S1');
      expect(await store.readToken(), 'student-tok');
    });

    test('saves exactly one student as the link roster and active profile', () async {
      final adapter = FakeWorkerAdapter((_) => ok(loginJson()));
      await repoFor(adapter).confirm(
        schoolToken: 'tok',
        classId: 'C1',
        studentId: 'S1',
        foundVia: MatchSource.classRoster,
      );

      // getForeverList with an identity fromJson is LocalCache's own way to
      // read back a raw list of maps — there is no separate
      // "getForeverRawList" accessor on LocalCache.
      final roster = cache.getForeverList<Map<String, dynamic>>(
        CacheKeys.linkRoster(),
        (json) => json,
      )!;
      expect(roster, hasLength(1));
      expect(roster.single['student_id'], 'S1');

      final active = cache.getForeverRaw(CacheKeys.activeProfile())!;
      expect(active['learner_id'], 'S1');
      expect(active['student_name'], 'Asha');
      expect(active['phone'], '');
    });

    test('does not disturb an already-saved school session', () async {
      final seed = FakeWorkerAdapter(
        (_) => ok({
          'school_token': 'school-tok',
          'school_name': 'ZP School',
          'expires_in': 3600,
        }),
      );
      final repo = repoFor(seed);
      await repo.resolveSchool('SC1234');

      final confirmAdapter = FakeWorkerAdapter((_) => ok(loginJson()));
      await repoFor(confirmAdapter).confirm(
        schoolToken: 'school-tok',
        classId: 'C1',
        studentId: 'S1',
        foundVia: MatchSource.classRoster,
      );

      final session = await repo.restoreSession();
      expect(session, isNotNull, reason: 'confirm must not clear the school session');
      expect(session!.schoolId, 'SC1234');
    });
  });

  group('restoreSession', () {
    test('null when nothing is saved', () async {
      final adapter = FakeWorkerAdapter((_) => ok({}));
      expect(await repoFor(adapter).restoreSession(), isNull);
    });

    test('null when the saved session has already expired', () async {
      await store.saveSchoolSession({
        'school_id': 'SC1234',
        'school_token': 'tok',
        'school_name': 'ZP School',
        'expires_at': DateTime.now()
            .subtract(const Duration(minutes: 1))
            .toIso8601String(),
      });
      final adapter = FakeWorkerAdapter((_) => ok({}));
      expect(await repoFor(adapter).restoreSession(), isNull);
    });

    test('null when school_id or school_token is blank', () async {
      await store.saveSchoolSession({
        'school_id': '',
        'school_token': '',
        'school_name': 'ZP School',
        'expires_at': DateTime.now()
            .add(const Duration(hours: 1))
            .toIso8601String(),
      });
      final adapter = FakeWorkerAdapter((_) => ok({}));
      expect(await repoFor(adapter).restoreSession(), isNull);
    });

    test('null when expires_at cannot be parsed', () async {
      await store.saveSchoolSession({
        'school_id': 'SC1234',
        'school_token': 'tok',
        'school_name': 'ZP School',
        'expires_at': 'not-a-date',
      });
      final adapter = FakeWorkerAdapter((_) => ok({}));
      expect(await repoFor(adapter).restoreSession(), isNull);
    });

    test('expiresIn reflects the remaining time, not the original value', () async {
      await store.saveSchoolSession({
        'school_id': 'SC1234',
        'school_token': 'tok',
        'school_name': 'ZP School',
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 10))
            .toIso8601String(),
      });
      final adapter = FakeWorkerAdapter((_) => ok({}));
      final session = await repoFor(adapter).restoreSession();
      expect(session!.info.expiresIn, closeTo(600, 5));
    });
  });

  group('forgetSession', () {
    test('clears the saved school session only', () async {
      final seedAdapter = FakeWorkerAdapter(
        (_) => ok({
          'school_token': 'tok',
          'school_name': 'ZP School',
          'expires_in': 3600,
        }),
      );
      final repo = repoFor(seedAdapter);
      await repo.resolveSchool('SC1234');
      expect(await repo.restoreSession(), isNotNull);

      await repo.forgetSession();
      expect(await repo.restoreSession(), isNull);
    });

    test('does not touch a student already signed in', () async {
      await store.saveStudentSession(
        phoneToken: '',
        studentTokens: {'S1': 'tok'},
        activeStudentId: 'S1',
      );
      final adapter = FakeWorkerAdapter((_) => ok({}));
      await repoFor(adapter).forgetSession();
      expect(await store.readStudentToken('S1'), 'tok');
    });
  });
}