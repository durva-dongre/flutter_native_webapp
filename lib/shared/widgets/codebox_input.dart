import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';

/// Shared red used for the "code not found" box border/text (SL-20a) and any
/// other school-flow error text that wants to match it exactly.
const Color schoolErrorColor = Color(0xFFD34B40);

/// A row of single-character boxes for a short code, in the app's OTP-screen
/// look (Figma SL-20): bigger, squarish boxes, no shadow, digits centred.
///
/// Built as ONE hidden text field that owns all keyboard input, with the
/// boxes as pure display -- not [length] separate `TextField`s. Earlier
/// versions used one `TextField` per box; whichever box currently had focus
/// was the only place a keystroke could land, so losing focus (a stray
/// click, a rebuild) silently stopped typing. With a single field behind the
/// whole row, any key the student presses while this widget is on screen
/// lands in the code, there is nothing else on this screen to misdirect it
/// to, and the whole row acts like one input the way the design means it to.
///
/// The row always takes the full width given to it and shrinks its own box
/// size (never below [minBoxSize]) and spacing to fit that width, so it
/// never overflows on a narrow phone even with [length] at 8 -- but it also
/// never grows past [boxSize] just because a wide desktop container gave it
/// more room than it needs. The caller only needs to put this inside
/// something that bounds the width (a `SizedBox(width: ...)` or an
/// `Expanded`/`Flexible` in a `Row`), not a plain unbounded `Row`. Generic --
/// used for the school code here, and fits any other short code the app
/// needs later (so it lives in `shared/widgets`, not inside one feature).
class CodeBoxInput extends StatefulWidget {
  const CodeBoxInput({
    required this.length,
    required this.onChanged,
    this.initialValue = '',
    this.enabled = true,
    this.autoFocus = false,
    this.boxSize = const Size(60, 68),
    this.minBoxSize = const Size(36, 48),
    this.spacing = 10,
    this.keyboardType = TextInputType.number,
    this.digitsOnly = true,
    this.error = false,
    this.onSubmitted,
    super.key,
  });

  /// How many boxes (and characters) the code has.
  final int length;

  /// Pre-fills the boxes. Longer than [length] is truncated; shorter leaves
  /// the rest empty.
  final String initialValue;

  final bool enabled;

  /// Focuses the field as soon as it appears, so the student can start
  /// typing right away without tapping a box first.
  final bool autoFocus;

  /// The box's preferred size (Figma SL-20: roughly square, generously
  /// sized). This is also the size used when the available width comfortably
  /// fits [length] boxes -- the boxes do not keep growing just because more
  /// width is available.
  final Size boxSize;

  /// The smallest the boxes are allowed to shrink to on a narrow phone.
  final Size minBoxSize;

  /// The preferred gap between boxes. Shrinks along with the boxes on a
  /// narrow phone, down to a small floor so the boxes never touch.
  final double spacing;

  final TextInputType keyboardType;

  /// Restricts the code to digits (0-9). Set to false for a code that also
  /// uses letters.
  final bool digitsOnly;

  /// SL-20a: when true, every box's border and text turn red (the typed
  /// code was resolved and the server said it doesn't exist) instead of the
  /// normal focus-ring styling. The digits stay exactly as typed -- this
  /// only recolors the boxes, it never clears them -- so the student can
  /// check each character against what their teacher gave them.
  final bool error;

  /// Called with the whole code every time it changes.
  final ValueChanged<String> onChanged;

  /// Called when Enter/Done is pressed, or the code reaches [length]
  /// characters, so a code typed in one go can be submitted without reaching
  /// for a mouse.
  final VoidCallback? onSubmitted;

  @override
  State<CodeBoxInput> createState() => _CodeBoxInputState();
}

class _CodeBoxInputState extends State<CodeBoxInput> {
  late final TextEditingController _controller;
  late final FocusNode _node;

  @override
  void initState() {
    super.initState();
    final value = widget.initialValue.length > widget.length
        ? widget.initialValue.substring(0, widget.length)
        : widget.initialValue;
    _controller = TextEditingController(text: value)
      ..selection = TextSelection.collapsed(offset: value.length);
    _node = FocusNode();
    _node.addListener(() => setState(() {})); // repaint the focus ring
  }

  @override
  void dispose() {
    _controller.dispose();
    _node.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    final value = raw.length > widget.length
        ? raw.substring(0, widget.length)
        : raw;
    if (value != raw) {
      _controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    widget.onChanged(value);
    if (value.length == widget.length) widget.onSubmitted?.call();
  }

  void _focusField() {
    if (widget.enabled) _node.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final n = widget.length;
        final maxWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        // Start from the preferred size and only shrink -- never grow past
        // it -- down to `minBoxSize` if `length` boxes at the preferred size
        // would not fit `maxWidth`.
        var boxWidth = widget.boxSize.width;
        var boxHeight = widget.boxSize.height;
        var spacing = widget.spacing;
        if (n > 0) {
          final wanted = boxWidth * n + spacing * (n - 1);
          if (wanted > maxWidth) {
            final scale = (maxWidth / wanted).clamp(0.0, 1.0);
            final minScale = widget.minBoxSize.width / widget.boxSize.width;
            final clampedScale = scale < minScale ? minScale : scale;
            boxWidth = widget.boxSize.width * clampedScale;
            boxHeight = widget.boxSize.height * clampedScale;
            spacing = widget.spacing * clampedScale;
          }
        }
        final fontSize = (boxHeight * 0.4).clamp(16.0, 30.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _focusField,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // The real input: captures every keystroke regardless of which
              // box, if any, "looks" focused. Fully transparent and sized to
              // nothing visible -- the boxes below are what the student
              // actually sees.
              SizedBox(
                width: 0,
                height: 0,
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: _controller,
                    focusNode: _node,
                    enabled: widget.enabled,
                    autofocus: widget.autoFocus,
                    keyboardType: widget.keyboardType,
                    maxLength: widget.length,
                    textInputAction: TextInputAction.done,
                    inputFormatters: widget.digitsOnly
                        ? [FilteringTextInputFormatter.digitsOnly]
                        : null,
                    decoration: const InputDecoration(counterText: ''),
                    onChanged: _onChanged,
                    onSubmitted: (_) => widget.onSubmitted?.call(),
                  ),
                ),
              ),
              // The visible boxes, purely reflecting `_controller`'s value.
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final value = _controller.text;
                  // The box the NEXT character will land in -- this is the
                  // one that gets the focus ring, so the ring tracks typing
                  // instead of a per-box focus node that could fall out of
                  // sync with where input actually goes.
                  final activeIndex =
                      value.length < n ? value.length : n - 1;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < n; i++) ...[
                        if (i > 0) SizedBox(width: spacing),
                        _CodeBoxDisplay(
                          char: i < value.length ? value[i] : '',
                          size: Size(boxWidth, boxHeight),
                          fontSize: fontSize,
                          focused: _node.hasFocus && i == activeIndex,
                          error: widget.error,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One box's visual appearance only -- no input handling of its own. The
/// digit is centred both ways with a plain `Center` + `Text`, so alignment
/// does not depend on `TextField`'s internal baseline/padding behaviour.
class _CodeBoxDisplay extends StatelessWidget {
  const _CodeBoxDisplay({
    required this.char,
    required this.size,
    required this.fontSize,
    required this.focused,
    this.error = false,
  });

  final String char;
  final Size size;
  final double fontSize;
  final bool focused;
  final bool error;

  @override
  Widget build(BuildContext context) {
    // SL-20a: error wins over the focus ring -- a box that's being
    // highlighted as wrong stays red even if it happens to be the active
    // one, rather than flickering back to the accent color.
    final borderColor = error
        ? schoolErrorColor
        : (focused ? AppTheme.buttonColor : AppTheme.borderColor);
    final textColor = error ? schoolErrorColor : AppTheme.textColor;
    final fillColor = error ? const Color(0xFFFDECEC) : Colors.white;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: focused || error ? 2 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        char,
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: textColor,
          height: 1,
        ),
      ),
    );
  }
}