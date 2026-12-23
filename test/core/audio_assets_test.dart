import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The clips come from scripts/make_audio.py (documentation/audio.md). A clip is
// out of date when its text changed in the .arb file and the audio was not made
// again (R-54). A changed name word is not caught here: it changes the hash only.
void main() {
  final index =
      jsonDecode(File('assets/audio/index.json').readAsStringSync())
          as Map<String, dynamic>;
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('every clip exists and is not out of date', () {
    var clips = 0;
    index.forEach((key, langs) {
      (langs as Map<String, dynamic>).forEach((lang, entry) {
        clips++;
        final file = File('assets/audio/$lang/${entry['hash']}.mp3');
        expect(file.existsSync(), isTrue, reason: '$key/$lang: ${file.path}');
        final arb =
            jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
                as Map<String, dynamic>;
        expect(
          arb[key],
          entry['source'],
          reason: '$key/$lang text changed: run scripts/make_audio.py again',
        );
      });
    });
    expect(clips, greaterThan(0));
  });

  test('every audio language folder is listed in pubspec.yaml', () {
    for (final dir in Directory(
      'assets/audio',
    ).listSync().whereType<Directory>()) {
      final name = dir.path.split('/').last;
      expect(pubspec, contains('- assets/audio/$name/'));
    }
  });
}
