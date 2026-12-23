import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_breakpoints.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/app_icon.dart';
import '../../domain/profile/student_language_provider.dart';
import '../../domain/tap_buddy/tap_buddy_provider.dart';
import '../../l10n/l10n.dart';
import '../text/first_name.dart';
import '../widgets/app_primary_button.dart';
import '../widgets/speaker_button.dart';
import 'ask_tap_chat.dart';

/// Opens the Ask TAP panel (design M-S-06). [screen] says where the student is
/// (`home` or `activity`); it goes to the AI with the language and [extra]
/// (for example the unit and the step). [fromActivity] adds "Back to my activity" under each answer.
Future<void> showAskTapSheet(
  BuildContext context, {
  required String studentName,
  required String screen,
  Map<String, Object?> extra = const {},
  bool fromActivity = false,
}) {
  // The answers can be selected and copied.
  Widget panel() => SelectionArea(
    child: AskTapSheet(
      studentName: studentName,
      screen: screen,
      extra: extra,
      fromActivity: fromActivity,
    ),
  );
  // Desktop (Figma S-06): a 440 wide panel on the right, full height, and the
  // page behind it dimmed 50%.
  if (AppBreakpoints.isWide(context)) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: const Color(0x80000000),
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
        child: child,
      ),
      pageBuilder: (_, _, _) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.white,
          child: SizedBox(width: 440, height: double.infinity, child: panel()),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => panel(),
  );
}

class AskTapSheet extends ConsumerStatefulWidget {
  const AskTapSheet({
    super.key,
    required this.studentName,
    required this.screen,
    this.extra = const {},
    this.fromActivity = false,
  });

  final String studentName;
  final String screen;
  final Map<String, Object?> extra;
  final bool fromActivity;

  @override
  ConsumerState<AskTapSheet> createState() => _AskTapSheetState();
}

class _AskTapSheetState extends ConsumerState<AskTapSheet> {
  late final AskTapChat _chat;
  final _text = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    final repo = ref.read(tapBuddyRepositoryProvider);
    final language = ref.read(studentLanguageProvider);
    _chat = AskTapChat(
      ask: (message) => repo.ask(
        message,
        context: {
          'screen': widget.screen,
          'language': language,
          ...widget.extra,
        },
      ),
    )..addListener(_onChat);
  }

  void _onChat() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _chat.dispose();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String message) {
    _text.clear();
    _chat.send(message);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = AppBreakpoints.isWide(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        // Desktop: the panel fills the height. Phone: 90% of the screen.
        height: wide ? null : MediaQuery.sizeOf(context).height * 0.9,
        child: ListenableBuilder(
          listenable: _chat,
          builder: (context, _) => Column(
            children: [
              _Header(
                wide: wide,
                onClose: () => Navigator.of(context).maybePop(),
              ),
              const Divider(height: 1, color: AppTheme.borderColor),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.all(16),
                  children: [
                    Center(
                      child: _TodayChip(label: l.askTapToday, wide: wide),
                    ),
                    const SizedBox(height: 12),
                    _Bubble(
                      text: l.askTapHello(firstName(widget.studentName)),
                      speak: true,
                    ),
                    for (final line in _chat.lines) _lineView(l, line),
                    if (_chat.sending) const _Bubble(text: '…'),
                    if (widget.fromActivity && _chat.answered) ...[
                      const SizedBox(height: 12),
                      AppPrimaryButton(
                        label: l.askTapBack,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ],
                  ],
                ),
              ),
              _InputBar(
                controller: _text,
                enabled: !_chat.sending,
                onSend: _send,
                hint: l.askTapHint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lineView(AppLocalizations l, AskTapLine line) => switch (line.kind) {
    AskTapLineKind.user => _Bubble(text: line.text, user: true),
    AskTapLineKind.bot => _Bubble(text: line.text, speak: true),
    AskTapLineKind.busy => _Bubble(text: l.askTapBusy, speak: true),
    AskTapLineKind.failed => _Bubble(text: l.askTapFailed, speak: true),
  };
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose, required this.wide});

  final VoidCallback onClose;

  /// Desktop sizes of the Figma "Chat Header": 44 picture, 18 / 14 text, 44 close.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: wide ? 22 : 18,
            backgroundColor: AppTheme.classroomMessageSurface,
            child: ClipOval(
              child: Image.asset(
                'assets/onboarding/TAP-bot.png',
                width: wide ? 44 : 36,
                height: wide ? 44 : 36,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.askTapTitle,
                  style: wide
                      ? GoogleFonts.inter(
                          fontSize: 18,
                          height: 24 / 18,
                          fontWeight: FontWeight.w500,
                        )
                      : GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                ),
                Text(
                  wide
                      ? context.l10n.askTapSubtitle.toUpperCase()
                      : context.l10n.askTapSubtitle,
                  style: GoogleFonts.inter(
                    fontSize: wide ? 14 : 12,
                    height: wide ? 20 / 14 : null,
                    fontWeight: wide ? FontWeight.w500 : null,
                    color: wide
                        ? const Color(0xFF6E6E7A)
                        : AppTheme.subheadingColor,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onClose,
            icon: const AppIcon(AppIcons.close),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFF0F0F4),
              fixedSize: wide ? const Size(44, 44) : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayChip extends StatelessWidget {
  const _TodayChip({required this.label, required this.wide});

  final String label;
  final bool wide; // Figma desktop chip: 40 high, 18 medium

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: wide ? 16 : 14,
      vertical: wide ? 8 : 4,
    ),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Text(
      label,
      style: wide
          ? GoogleFonts.inter(
              fontSize: 18,
              height: 24 / 18,
              fontWeight: FontWeight.w500,
            )
          : GoogleFonts.inter(fontSize: 12),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, this.user = false, this.speak = false});

  final String text;
  final bool user;

  /// TAP Buddy's bubbles show the speaker icon (Figma S-06): the Worker reads
  /// the text aloud when it is tapped.
  final bool speak;

  @override
  Widget build(BuildContext context) {
    // Figma "Message Bubble/desktop": radius 20, padding 16 and 12, text 18 / 27,
    // 320 wide in the panel. On the phone the older 14 / 14 look stays.
    final wide = AppBreakpoints.isWide(context);
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: wide ? 8 : 4), // rows 16 apart
        constraints: BoxConstraints(
          maxWidth: wide ? 320 : MediaQuery.sizeOf(context).width * 0.8,
        ),
        padding: wide
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: user
              ? const Color(0xFFE2F5E9)
              : AppTheme.classroomMessageSurface,
          borderRadius: BorderRadius.circular(wide ? 20 : 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: Text(
                text,
                style: wide
                    ? GoogleFonts.inter(
                        fontSize: 18,
                        height: 27 / 18,
                        color: AppTheme.textColor,
                      )
                    : GoogleFonts.inter(fontSize: 14, height: 1.4),
              ),
            ),
            if (speak) SpeakerButton(speak: text),
          ],
        ),
      ),
    );
  }
}

/// The Figma "Dual-Input Bar": a grey pill field (Body Large) and a 48 round
/// purple send button with an arrow that points right. The `+`, emoji and mic
/// of the Figma are left out: Ask TAP takes text only (no attachments), the
/// phone keyboard has emojis, and the WhatsApp browser has no speech input.
// Desktop has an emoji button.
// shortcut: no `+` or microphone (product bug #61). Add them when the Worker
// takes attachments and speech to text is available.
class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.onSend,
    required this.hint,
  });

  final TextEditingController controller;
  final bool enabled;
  final void Function(String) onSend;
  final String hint;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              maxLength: 300,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              onSubmitted: onSend,
              style: AppText.bodyLarge(),
              decoration: InputDecoration(
                hintText: hint,
                suffixIcon: AppBreakpoints.isWide(context)
                    ? _EmojiButton(controller: controller, enabled: enabled)
                    : null,
                hintStyle: AppText.bodyLarge(color: const Color(0xFF6E6E7A)),
                counterText: '',
                filled: true,
                fillColor: const Color(0xFFEEEEF1),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9999),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: enabled ? () => onSend(controller.text) : null,
            icon: const AppIcon(AppIcons.arrowRight, color: Colors.white),
            style: IconButton.styleFrom(
              backgroundColor: AppTheme.buttonColor,
              fixedSize: const Size(48, 48),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A few common emojis, for a computer: a phone keyboard has its own.
// shortcut: a fixed list, no search. Use an emoji package if children need all.
class _EmojiButton extends StatelessWidget {
  const _EmojiButton({required this.controller, required this.enabled});

  final TextEditingController controller;
  final bool enabled;

  static const _emojis = [
    '😀',
    '😄',
    '😂',
    '😊',
    '😍',
    '🤩',
    '😎',
    '🤔',
    '😕',
    '😢',
    '😮',
    '😴',
    '👍',
    '👎',
    '👏',
    '🙏',
    '🙌',
    '💪',
    '❤️',
    '🔥',
    '⭐',
    '🎉',
    '✅',
    '❓',
    '🎨',
    '📷',
    '🎥',
    '📚',
    '💡',
    '🚀',
  ];

  /// Puts [emoji] where the cursor is. The field's limit of 300 still holds.
  void _insert(String emoji) {
    final text = controller.text;
    final selection = controller.selection.isValid
        ? controller.selection
        : TextSelection.collapsed(offset: text.length);
    final next = text.replaceRange(selection.start, selection.end, emoji);
    if (next.characters.length > 300) return;
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(
        offset: selection.start + emoji.length,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      SizedBox(
        width: 288,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            children: [
              for (final emoji in _emojis)
                InkWell(
                  onTap: () => _insert(emoji),
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Text(emoji, style: const TextStyle(fontSize: 24)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
    builder: (context, menu, _) => IconButton(
      tooltip: context.l10n.askTapEmoji,
      onPressed: enabled
          ? () => menu.isOpen ? menu.close() : menu.open()
          : null,
      // The emoji itself as the icon: the app's icon set has none.
      icon: const Text('😊', style: TextStyle(fontSize: 22)),
    ),
  );
}
