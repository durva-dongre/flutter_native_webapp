/// The text a voice reads for a chat message: no emojis, no `*bold*` marks, one
/// line, and a stop mark at each line end (Hindi: `।`).
///
/// A copy of `speak_text()` in `scripts/make_audio.py`. Both must pass
/// `scripts/speak_text_cases.json`.
String speakText(String text) {
  final clean = text.replaceAll(_emoji, '').replaceAll('*', '');
  final lines = [
    for (final line in clean.split('\n'))
      line
          .replaceAll(RegExp(r'\s+'), ' ')
          .replaceAllMapped(RegExp(r'\s+([,.!?।])'), (m) => m[1]!)
          .trim(),
  ];
  final stop = RegExp('[ऀ-ॿ]').hasMatch(clean) ? '।' : '.';
  return [
    for (final line in lines)
      if (line.isNotEmpty) _ends.any(line.endsWith) ? line : '$line$stop',
  ].join(' ');
}

final _emoji = RegExp('[\u{1F000}-\u{1FAFF}←-⇿⌀-⏿☀-➿⬀-⯿️‍]', unicode: true);

// A line that ends in a comma runs on into the next line.
const _ends = ['.', '!', '?', '।', '…', ':', ','];
