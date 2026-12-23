import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/http_client_provider.dart';
import '../web/clip_player.dart';

/// `assets/audio/index.json`: app text key -> language -> clip (documentation/audio.md).
final audioIndexProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final text = await rootBundle.loadString('assets/audio/index.json');
  return jsonDecode(text) as Map<String, dynamic>;
});

/// The asset path of the clip for [key] in [lang], or null. No clip means no
/// speaker icon, and the app never plays another language (R-55).
String? clipPathFor(Map<String, dynamic>? index, String key, String lang) {
  final hash = (index?[key] as Map<String, dynamic>?)?[lang]?['hash'];
  return hash == null ? null : 'assets/audio/$lang/$hash.mp3';
}

/// Starts a clip and returns its stop function. Tests replace it.
final clipEngineProvider =
    Provider<void Function() Function(String, void Function())>(
      (ref) => playClip,
    );

/// The browser address of the voice for [text] (already cleaned with `speakText`)
/// in [lang] (`hi-IN` or `en-IN`). The Worker makes the MP3 and keeps it in R2.
/// The same text is asked once per visit.
final speechUrlProvider =
    Provider<Future<String> Function(String text, String lang)>((ref) {
      final cache = <String, String>{};
      return (text, lang) async {
        final key = '$lang|$text';
        final hit = cache[key];
        if (hit != null) return hit;
        final bytes = await ref
            .read(httpClientProvider)
            .postBytes('/tts/speak', body: {'text': text, 'language': lang});
        return cache[key] = mp3Url(
          bytes,
        ); // a failure is not kept: a tap retries
      };
    });

/// The clip that is playing now (its asset path), or null. One clip plays at a
/// time: a tap on another icon stops the first. A tap on the same icon stops it,
/// and a tap after that plays it again.
class ClipPlayer extends AutoDisposeNotifier<String?> {
  void Function()? _stop;

  @override
  String? build() {
    ref.onDispose(() => _stop?.call()); // leaving the screen stops the sound
    return null;
  }

  /// [path] names the clip. For a voice from the Worker, [url] gives its address:
  /// the icon shows "playing" while it loads, and a tap then cancels it.
  Future<void> toggle(String path, {Future<String> Function()? url}) async {
    final wasPlaying = state == path;
    _stop?.call();
    _stop = null;
    state = null;
    if (wasPlaying) return;
    state = path;
    var address = path;
    if (url != null) {
      try {
        address = await url();
      } catch (_) {
        if (state == path) state = null;
        return;
      }
      if (state != path) return; // stopped while loading
    }
    _stop = ref.read(clipEngineProvider)(address, () {
      if (state == path) {
        _stop = null;
        state = null;
      }
    });
  }
}

final clipPlayerProvider = NotifierProvider.autoDispose<ClipPlayer, String?>(
  ClipPlayer.new,
);
