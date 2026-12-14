import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// R-74 changed (2026-12-14): the Edit profile screen saves the name and the
/// language with `/profile/update_profile`. R-35 and R-73: Me still has no Sign
/// out and no theme switch. About TAP is gone.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('the Edit profile screen does no network work itself', () {
    final text = read(
      'lib/features/settings/presentation/edit_profile_screen.dart',
    );
    expect(text.contains('toUpdates'), isFalse);
    expect(text.contains('Dio'), isFalse);
    expect(text.contains('http'), isFalse);
  });

  test('Me has no Sign out or theme switch (R-35, R-73)', () {
    final text = read('lib/features/me/presentation/me_view.dart');
    for (final word in ['Sign out', 'Log out', 'Dark mode', 'Light mode']) {
      expect(text.contains(word), isFalse, reason: word);
    }
    // Whole words only: `AppTheme` is the colour set, not a theme switch.
    expect(RegExp(r'(?<![A-Za-z])Theme\b').hasMatch(text), isFalse);
  });

  test('the About TAP page is gone', () {
    expect(File('assets/profile-screen/about_tap.json').existsSync(), isFalse);
    expect(
      File('lib/features/settings/services/about_tap_loader.dart').existsSync(),
      isFalse,
    );
  });
}
