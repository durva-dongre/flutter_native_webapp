import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regression guards, in the style of `no_old_learner_routes_test.dart` /
/// `no_password_login_test.dart`: fail if a removed v5 pattern creeps back
/// in. These intentionally grep source text rather than import and
/// introspect types, since the whole point is to catch a *reintroduction*
/// of code that compiles fine on its own but reopens an architecture the
/// team deliberately closed off.
void main() {
  // Resolve the repo root relative to this test file so it works whether
  // run from the repo root or from a different CWD.
  late Directory repoRoot;

  setUpAll(() {
    var dir = Directory.current;
    while (!File('${dir.path}/pubspec.yaml').existsSync()) {
      final parent = dir.parent;
      if (parent.path == dir.path) {
        throw StateError('could not locate repo root (no pubspec.yaml found)');
      }
      dir = parent;
    }
    repoRoot = dir;
  });

  List<String> readAll(String relativeDir) {
    final dir = Directory('${repoRoot.path}/$relativeDir');
    if (!dir.existsSync()) return const [];
    // Exclude this test file itself: it necessarily names the very patterns
    // it is checking for (in its own test descriptions, `reason:` strings and
    // `contains(...)` arguments), so scanning it would always self-trigger.
    return dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('no_legacy_school_patterns_test.dart'))
        .map((f) => f.readAsStringSync())
        .toList();
  }

  test(
    'no remaining "class list from resolve" code path (v5: classes are '
    'found by code only, never listed from resolve)',
    () {
      final sources = [
        ...readAll('lib/domain/auth_school'),
        ...readAll('lib/features/auth_school'),
      ];
      for (final src in sources) {
        // SchoolInfo must never grow a `classes` field, and nothing should
        // parse a `List<SchoolClass>` out of a resolve-style response.
        expect(
          src.contains('List<SchoolClass>') && src.contains("json['classes']"),
          isFalse,
          reason:
              'found a classes-from-resolve parsing pattern; classes must '
              'only ever come from findClassByCode',
        );
      }
    },
  );

  test(
    'no register_new / self-registration endpoint reference anywhere in '
    'lib/features/auth_school or lib/domain/auth_school',
    () {
      final sources = [
        ...readAll('lib/domain/auth_school'),
        ...readAll('lib/features/auth_school'),
      ];
      for (final src in sources) {
        expect(
          src.contains('register_new'),
          isFalse,
          reason:
              'register_new no longer exists server-side (v5); self-'
              'registration was replaced by SchoolNoMatchScreen',
        );
      }
    },
  );

  test('AppRoutes.schoolRegister is not referenced anywhere', () {
    final sources = [
      ...readAll('lib'),
      ...readAll('test'),
    ];
    for (final src in sources) {
      expect(
        src.contains('schoolRegister'),
        isFalse,
        reason:
            "AppRoutes.schoolRegister is gone (school_navigation.dart's own "
            'doc comment: "AppRoutes.schoolRegister is gone")',
      );
    }
  });
}