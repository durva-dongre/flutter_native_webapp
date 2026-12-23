import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/audio/speak_text.dart';
import '../../l10n/l10n.dart';
import '../audio/clip_audio.dart';

/// The pill under TAP Buddy on the start page (Figma C01 and M-C01). The Worker
/// reads [speak] aloud. It says "Play audio" first, and "Hear again" after the
/// first tap. Hindi and English only: other languages show no button.
class HearAgainButton extends ConsumerStatefulWidget {
  const HearAgainButton({super.key, required this.speak, this.wide = false});

  final String speak;

  /// Desktop: 48 high, text 18. Phone: 40 high, text 16.
  final bool wide;

  @override
  ConsumerState<HearAgainButton> createState() => _HearAgainButtonState();
}

class _HearAgainButtonState extends ConsumerState<HearAgainButton> {
  bool _tapped = false;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final voice = const {'hi': 'hi-IN', 'en': 'en-IN'}[lang];
    final text = speakText(widget.speak);
    if (voice == null || text.isEmpty) return const SizedBox.shrink();
    final path = 'voice:$voice|$text';
    final playing = ref.watch(clipPlayerProvider) == path;
    final l = context.l10n;
    final label = _tapped ? l.classHearAgainAfter : l.classHearAgain;
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: label,
      child: Material(
        color: AppTheme.imageBgColor,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () {
            setState(() => _tapped = true);
            ref
                .read(clipPlayerProvider.notifier)
                .toggle(
                  path,
                  url: () => ref.read(speechUrlProvider)(text, voice),
                );
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: widget.wide ? 20 : 16,
              vertical: widget.wide ? 12 : 8,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  playing
                      ? Icons.stop_circle_outlined
                      : Icons.volume_up_rounded,
                  size: widget.wide ? 24 : 20,
                  color: const Color(0xFF3E3EA8),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: widget.wide ? 18 : 16,
                    height: 24 / (widget.wide ? 18 : 16),
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF3E3EA8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
