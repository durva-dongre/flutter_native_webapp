import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

/// Plays a bundled audio file and returns a function that stops it. [onEnded] runs
/// when the clip ends or cannot play. A tap started it, so the browser allows it.
void Function() playClip(String assetPath, void Function() onEnded) {
  final audio = web.HTMLAudioElement()
    ..src = assetPath.startsWith('blob:')
        ? assetPath
        : ui_web.assetManager.getAssetUrl(assetPath)
    ..onended = ((web.Event _) => onEnded()).toJS
    ..onerror = ((web.Event _) => onEnded()).toJS;
  audio.play().toDart.then((_) {}, onError: (_) => onEnded());
  return () => audio.pause();
}

/// A browser address for MP3 [bytes], so [playClip] can play a voice that came from the Worker.
String mp3Url(Uint8List bytes) => web.URL.createObjectURL(
  web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'audio/mpeg')),
);
