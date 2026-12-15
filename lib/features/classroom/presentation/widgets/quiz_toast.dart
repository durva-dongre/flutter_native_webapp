import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../models/class_chat_message_model.dart';

/// The Figma "Quiz Toast" (M-C21): a floating 300 x 80 card for a right answer.
/// [points] is the value of one right answer from `/app/config`
/// (`quiz.points_per_correct_answer`). The Worker still gives the real points once,
/// at the end (R-41, R-91), so this is the rule's value, not a receipt.
class QuizToast extends StatelessWidget {
  const QuizToast({this.points, super.key});

  final int? points;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('quiz-toast'),
    width: 300,
    height: 80,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: const Color(0xFFE4F5EA),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        const Text(
          '🎉',
          style: TextStyle(
            fontSize: 24,
            height: 32 / 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            context.l10n.classCorrect,
            style: AppText.heading(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (points != null && points! > 0) ...[
          const SizedBox(width: 8),
          Text(
            context.l10n.classToastPoints(points!),
            key: const ValueKey('quiz-toast-points'),
            style: AppText.body(color: AppTheme.subheadingColor),
          ),
        ],
      ],
    ),
  );
}

bool _isCorrectFeedback(ClassChatMessage m) =>
    m.contentType == ClassChatContentType.quizFeedback &&
    m.data['isCorrect'] == true;

/// A right answer is shown as the toast only, and not as a card in the chat.
/// When the question has an explanation, the card stays so it is not lost.
bool isToastOnlyFeedback(ClassChatMessage m) =>
    _isCorrectFeedback(m) &&
    ((m.data['explanation'] as String?)?.trim().isEmpty ?? true);

/// Shows the [QuizToast] over [child], 8 under the top, when a new right answer
/// appears in [messages]. It closes by itself, or with a tap. Answers that were
/// already there (the chat was opened again) show nothing.
class QuizToastLayer extends StatefulWidget {
  const QuizToastLayer({
    super.key,
    required this.listenable,
    required this.messages,
    required this.child,
    this.visibleFor = const Duration(seconds: 3),
    this.points,
  });

  /// Tells that the messages may have changed (the chat controller).
  final Listenable listenable;
  final List<ClassChatMessage> Function() messages;
  final Widget child;
  final Duration visibleFor;

  /// What one right answer gives (`/app/config`). Null when not known.
  final int? points;

  @override
  State<QuizToastLayer> createState() => _QuizToastLayerState();
}

class _QuizToastLayerState extends State<QuizToastLayer> {
  final Set<String> _seen = {};
  String? _showing;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _seen.addAll(widget.messages().where(_isCorrectFeedback).map((m) => m.id));
    widget.listenable.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(covariant QuizToastLayer old) {
    super.didUpdateWidget(old);
    if (old.listenable != widget.listenable) {
      old.listenable.removeListener(_onChanged);
      widget.listenable.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _onChanged() {
    String? fresh;
    for (final m in widget.messages().where(_isCorrectFeedback)) {
      if (_seen.add(m.id)) fresh = m.id;
    }
    if (fresh == null || !mounted) return;
    _timer?.cancel();
    setState(() => _showing = fresh);
    _timer = Timer(widget.visibleFor, _close);
  }

  void _close() {
    _timer?.cancel();
    if (mounted) setState(() => _showing = null);
  }

  @override
  Widget build(BuildContext context) {
    // Desktop (Figma C21, 2189:11815): 156 from the top of the page, so 70 under
    // the header, at the right, 12 from the edge.
    final wide = AppBreakpoints.isWide(context);
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned(
          top: wide ? 70 : 8,
          left: 0,
          right: wide ? 12 : 0,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _showing == null
                ? const SizedBox.shrink()
                : Align(
                    alignment: wide ? Alignment.topRight : Alignment.topCenter,
                    key: ValueKey(_showing),
                    child: Semantics(
                      liveRegion: true,
                      child: GestureDetector(
                        onTap: _close,
                        child: QuizToast(points: widget.points),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
