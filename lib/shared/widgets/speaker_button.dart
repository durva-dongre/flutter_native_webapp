import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/audio/speak_text.dart';
import '../../l10n/l10n.dart';
import '../audio/clip_audio.dart';

/// The speaker icon on a TAP Buddy bubble (Figma M-C03 and others). It shows only
/// when there is a clip for [audioKey] in the app language. A tap plays the clip,
/// and a tap while it plays stops it.
///
/// With [speak] (the text on the bubble) there is no bundled clip: the Worker
/// makes the voice when the child taps (documentation/audio.md). Hindi and
/// English only.
class SpeakerButton extends ConsumerWidget {
  const SpeakerButton({super.key, this.audioKey, this.speak})
    : assert((audioKey == null) != (speak == null));

  final String? audioKey;
  final String? speak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = Localizations.localeOf(context).languageCode;
    final text = speak == null ? null : speakText(speak!);
    final voice = const {'hi': 'hi-IN', 'en': 'en-IN'}[lang];
    final index = ref.watch(audioIndexProvider).valueOrNull;
    final path = text == null
        ? clipPathFor(index, audioKey!, lang)
        : (voice == null || text.isEmpty ? null : 'voice:$voice|$text');
    if (path == null) return const SizedBox.shrink();
    final playing = ref.watch(clipPlayerProvider) == path;
    final l = context.l10n;
    return Semantics(
      button: true,
      label: playing ? l.audioStop : l.audioPlay,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref
            .read(clipPlayerProvider.notifier)
            .toggle(
              path,
              url: text == null
                  ? null
                  : () => ref.read(speechUrlProvider)(text, voice!),
            ),
        // 20 across as in the Figma, with a larger area to tap.
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            playing ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
            size: 20,
            color: AppTheme.buttonColor,
          ),
        ),
      ),
    );
  }
}
