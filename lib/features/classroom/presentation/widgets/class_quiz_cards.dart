import 'package:flutter/material.dart';

import '../../../../core/theme/app_text.dart';
import '../../../../l10n/l10n.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_theme.dart';
import '../../models/class_chat_message_model.dart';
import 'class_card_shell.dart';
import '../../../../shared/widgets/app_primary_button.dart';

/// A quiz question (Figma M-C21): the question in a card, then each answer as its
/// own full-width row, then Confirm. [awaiting] says the student may answer now.
class ClassQuizQuestionCard extends StatefulWidget {
  const ClassQuizQuestionCard({
    super.key,
    required this.message,
    required this.awaiting,
    required this.onAnswer,
  });

  final ClassChatMessage message;
  final bool awaiting;
  final void Function(String optionKey) onAnswer;

  @override
  State<ClassQuizQuestionCard> createState() => _ClassQuizQuestionCardState();
}

class _ClassQuizQuestionCardState extends State<ClassQuizQuestionCard> {
  String? _selectedKey;
  bool _confirmed = false;

  static const _selected = Color(0xFFE8E8FB);
  static const _selectedBorder = Color(0xFF5B5BD6);
  static const _right = Color(0xFFE4F5EA);
  static const _rightBorder = Color(0xFF2FA866);
  static const _wrong = Color(0xFFFCEFD6);
  static const _wrongBorder = Color(0xFFE8A13B);
  static const _border = Color(0xFFDEDEE3);

  @override
  Widget build(BuildContext context) {
    final questionIndex = widget.message.data['questionIndex'] as int? ?? 0;
    final question = widget.message.data['question'] as String? ?? '';
    final options =
        (widget.message.data['options'] as Map?)?.cast<String, String>() ??
        const {};
    final answerKey = widget.message.data['answerKey'] as String?;

    // Desktop (Figma C21, 2189:11815): the question and the answers are 800 wide,
    // labels 18 / 24 medium. shortcut: Figma has no Confirm button or image for
    // the question; the phone's stay (56 high) until the product team sends them.
    final wide = AppBreakpoints.isWide(context);
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('quiz-question'),
          // Figma "Quiz Answer Option/mobile": padding 12, a 2 px border, radius 20.
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border, width: 2),
          ),
          child: Text(
            context.l10n.classQuizQuestion(questionIndex + 1, question),
            style: GoogleFonts.inter(
              fontSize: 18,
              height: 24 / 18,
              fontWeight: wide ? FontWeight.w500 : FontWeight.w600,
              color: AppTheme.textColor,
            ),
          ),
        ),
        for (final option in options.entries) ...[
          const SizedBox(height: 16),
          _option(option.key, option.value, answerKey, wide),
        ],
        // Only while the student can answer: an answered question keeps no
        // greyed-out button in the chat.
        if (widget.awaiting && !_confirmed) ...[
          const SizedBox(height: 16),
          AppPrimaryButton(
            label: context.l10n.classConfirm,
            tall: true,
            onPressed: _selectedKey != null
                ? () {
                    setState(() => _confirmed = true);
                    widget.onAnswer(_selectedKey!);
                  }
                : null,
          ),
        ],
      ],
    );
    return wide
        ? Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: column,
            ),
          )
        : column;
  }

  Widget _option(String key, String text, String? answerKey, bool wide) {
    final selected = _selectedKey == key;
    var fill = Colors.white;
    var border = _border;
    const width = 2.0; // Figma: 2 px in every state
    var color = AppTheme.textColor;
    if (_confirmed) {
      if (key == answerKey) {
        fill = _right;
        border = _rightBorder;
      } else if (selected) {
        fill = _wrong;
        border = _wrongBorder;
      }
    } else if (selected) {
      fill = _selected;
      border = _selectedBorder;
      color = const Color(0xFF3E3EA8);
    }
    return InkWell(
      key: ValueKey('quiz-option-$key'),
      onTap: (widget.awaiting && !_confirmed)
          ? () => setState(() => _selectedKey = key)
          : null,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.all(12),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border, width: width),
        ),
        child: Text(
          text,
          style: wide
              ? GoogleFonts.inter(
                  fontSize: 18,
                  height: 24 / 18,
                  fontWeight: FontWeight.w500,
                  color: color,
                )
              : AppText.bodyLarge(color: color),
        ),
      ),
    );
  }
}

class ClassQuizFeedbackCard extends StatelessWidget {
  const ClassQuizFeedbackCard({required this.message, super.key});

  final ClassChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isCorrect = message.data['isCorrect'] as bool? ?? false;
    final explanation = message.data['explanation'] as String?;
    final correctOptionText = message.data['correctOptionText'] as String?;
    final earnedPoints = message.data['earnedPoints'] as int?;

    // Right answer: the Figma "Quiz Toast" (M-C21), 300 wide, kept in the chat.
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('quiz-feedback-box'),
        width: 300, // as wide as every TAP Buddy bubble
        padding: EdgeInsets.all(isCorrect ? 24 : 14),
        decoration: BoxDecoration(
          color: isCorrect ? const Color(0xFFE4F5EA) : const Color(0xFFFCEFD6),
          borderRadius: BorderRadius.circular(isCorrect ? 20 : 16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isCorrect)
                  const Text(
                    '🎉',
                    style: TextStyle(
                      fontSize: 24,
                      height: 32 / 24,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else
                  const Icon(
                    Icons.info_rounded,
                    size: 18,
                    color: Color(0xFFE29A22),
                  ),
                SizedBox(width: isCorrect ? 8 : 6),
                Text(
                  isCorrect
                      ? (earnedPoints != null
                            ? context.l10n.classCorrectPoints(earnedPoints)
                            : context.l10n.classCorrect)
                      : context.l10n.classNotQuite,
                  style: AppText.heading(),
                ),
              ],
            ),
            // A right answer does not say it again: the green row shows it.
            if (!isCorrect && correctOptionText != null) ...[
              const SizedBox(height: 8),
              Text(
                context.l10n.classCorrectAnswerIs(correctOptionText),
                style: AppText.label(color: const Color(0xFF4A4A55)),
              ),
            ],
            if (explanation != null && explanation.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                explanation,
                style: AppText.body(color: const Color(0xFF4A4A55)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ClassQuizSummaryCard extends StatelessWidget {
  const ClassQuizSummaryCard({required this.message, super.key});

  final ClassChatMessage message;

  @override
  Widget build(BuildContext context) {
    final correct = message.data['correct'] as int? ?? 0;
    final total = message.data['total'] as int? ?? 0;

    return ClassCardShell(
      child: Row(
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            color: Color(0xFFF4AC38),
            size: 28,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${message.text ?? context.l10n.classQuizDone}\n${context.l10n.classQuizScore(correct, total)}',
              style: AppText.label(),
            ),
          ),
        ],
      ),
    );
  }
}
