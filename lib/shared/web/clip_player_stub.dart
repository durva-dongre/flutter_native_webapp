import 'dart:typed_data';

/// Plays a bundled audio file and returns a function that stops it. Outside the
/// browser there is no sound.
void Function() playClip(String assetPath, void Function() onEnded) => () {};

String mp3Url(Uint8List bytes) => '';
