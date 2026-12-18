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
import 'package:tapapp/domain/auth_school/school_login_flow.dart';

import '../../../support/fake_worker.dart';

/// Spins up temp Hive boxes + a mock secure storage + a
/// `FakeWorkerAdapter`-backed `SchoolAuthRepository`, and wraps a
/// `SchoolLoginFlowNotifier` via a `ProviderContainer` with
/// `schoolAuthRepositoryProvider` overridden. Reused by nearly every
/// `school_login_flow` test and several screen widget tests, so each test
/// file doesn't repeat this boilerplate.
class SchoolFlowHarness {
  SchoolFlowHarness._(
    this._dir,
    this._values,
    this._indexes,
    this.container,
  );

  static Future<SchoolFlowHarness> start(FakeWorkerAdapter adapter) async {
    FlutterSecureStorage.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp('tap_school_harness_');
    Hive.init(dir.path);
    final values = await Hive.openBox<String>('values');
    final indexes = await Hive.openBox<String>('indexes');
    final cache = LocalCache.forTesting(values, indexes);
    final store = SecureTokenStore(const FlutterSecureStorage());
    final http = HttpClient(store, dio: Dio()..httpClientAdapter = adapter);
    final repo = SchoolAuthRepository(http, cache, store);
    final container = ProviderContainer(
      overrides: [
        schoolAuthRepositoryProvider.overrideWith((ref) async => repo),
      ],
    );
    return SchoolFlowHarness._(dir, values, indexes, container);
  }

  final Directory _dir;
  final Box<String> _values;
  final Box<String> _indexes;
  final ProviderContainer container;

  SchoolLoginFlowNotifier get notifier =>
      container.read(schoolLoginFlowProvider.notifier);
  SchoolLoginFlowState get state => container.read(schoolLoginFlowProvider);

  Future<void> close() async {
    container.dispose();
    await _values.close();
    await _indexes.close();
    await _dir.delete(recursive: true);
  }
}

/// Polls [check] every 10ms, up to ~2 seconds, until it returns true. Used to
/// wait for a fire-and-forget background call (e.g. the roster cache
/// warm-up kicked off by `confirmClassCode`) to land, without a fixed sleep
/// that would either flake under load or waste time when it lands sooner.
Future<void> pollUntil(bool Function() check) async {
  final end = DateTime.now().add(const Duration(seconds: 2));
  while (!check() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}