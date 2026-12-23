import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/audio/speak_text.dart';

// The same cases as scripts/make_audio.py selftest. If one side changes, both
// copies of speak_text must change.
void main() {
  final cases =
      jsonDecode(File('scripts/speak_text_cases.json').readAsStringSync())
          as List<dynamic>;
  for (final c in cases) {
    test('speakText: ${(c['in'] as String).split('\n').first}', () {
      expect(speakText(c['in'] as String), c['out']);
    });
  }
}
