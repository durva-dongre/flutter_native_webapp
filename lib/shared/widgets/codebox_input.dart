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
/// BUG FIX (ticket 1, first pass): `_onChanged` used to always force the
/// cursor to the END of the (possibly truncated) text on every single
/// change. That part was fixed by only clamping the selection when the text
/// actually overflows [length] (the paste case), and otherwise leaving
/// Flutter's own reported selection alone.
///
/// BUG FIX (ticket 1, second pass: "cannot backspace when the code is
/// wrong" / "cannot backspace once all boxes are full"): the hidden field
/// previously also set `maxLength: widget.length` directly on the
/// `TextField`, and was sized to a literal zero-by-zero box
/// (`SizedBox(width: 0, height: 0)`) wrapped in `Opacity(opacity: 0)`.
/// Together these two made backspacing a FULL field unreliable, especially
/// on web:
///   - `maxLength` runs Flutter's own `LengthLimitingTextInputFormatter`
///     ahead of this widget's `onChanged`. When the field is already at
///     exactly [length] characters and the student presses backspace, the
///     formatter pipeline has to reconcile "enforce the length limit" with
///     "a character was just deleted" in the same delta; on Flutter's web
///     text-editing path this combination can report a delta that gets
///     silently dropped rather than applied, so the backspace keystroke
///     never reaches `_controller` or `_onChanged` at all -- the code looks
///     stuck/un-editable once full, which is exactly ticket 1's symptom.
///   - A zero-sized `TextField` has no real hit-testable area of its own
///     and, on web, can have its internal composing/selection state reset
///     by a sibling rebuild (the `AnimatedBuilder` below rebuilds the whole
///     `Stack`, including this field's subtree, on every keystroke) more
///     easily than a field with a real (if invisible) size.
/// Fixed by removing `maxLength` from the `TextField` entirely -- the
/// length limit is still enforced, just entirely in this widget's own
/// `_onChanged` (which already truncated anything longer than [length]) --
/// and by giving the hidden field a real, fully-opaque-sized box
/// (`Size(1, 1)` is enough to be a stable text-editing surface; it is still
/// invisible via `Opacity(opacity: 0)` and sits under the visible boxes, so
/// nothing changes visually). With Flutter's own length-formatter out of
/// the picture, backspace, retyping a middle character, and editing the
/// last character of an already-full code all behave like a normal text
/// field at every length, including exactly at [length].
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
  void didUpdateWidget(CodeBoxInput old) {
    super.didUpdateWidget(old);
    // A caller-driven reset (e.g. the class-code screen clearing the field
    // after an edit) shows up as `initialValue` changing out from under an
    // already-built widget. Mirror that into the controller without
    // fighting the user's own typing: only when the text actually differs
    // from what we hold (not on every rebuild).
    if (old.initialValue != widget.initialValue &&
        _controller.text != widget.initialValue) {
      final value = widget.initialValue.length > widget.length
          ? widget.initialValue.substring(0, widget.length)
          : widget.initialValue;
      _controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _node.dispose();
    super.dispose();
  }

  /// BUG FIX (ticket 1, both passes -- see class doc comment): this only
  /// ever steps in to truncate an overflowing paste; every other change,
  /// including backspacing a full field or editing a middle/last character,
  /// is passed straight through with whatever selection Flutter itself
  /// computed. The length limit is enforced here and only here -- the
  /// `TextField` below no longer sets `maxLength`, which was the actual
  /// cause of backspace being swallowed once the field was full (see class
  /// doc comment for why).
  void _onChanged(String raw) {
    if (raw.length > widget.length) {
      final value = raw.substring(0, widget.length);
      _controller.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
      widget.onChanged(value);
      if (value.length == widget.length) widget.onSubmitted?.call();
      return;
    }
    widget.onChanged(raw);
    if (raw.length == widget.length) widget.onSubmitted?.call();
  }

  void _focusField() {
    if (widget.enabled) _node.requestFocus();
  }

  /// Tapping a specific box moves the caret there (rather than only ever to
  /// the end), so the student can go "back and forth" and fix a particular
  /// character directly instead of having to backspace through everything
  /// after it.
  void _focusAt(int index) {
    if (!widget.enabled) return;
    _node.requestFocus();
    final offset = index.clamp(0, _controller.text.length);
    _controller.selection = TextSelection.collapsed(offset: offset);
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
              // box, if any, "looks" focused. Invisible but NOT zero-sized
              // (see class doc comment, ticket 1 second pass) -- a 1x1 box
              // is still visually nothing (it sits under the real boxes and
              // is fully transparent), but gives the platform text-editing
              // layer a stable, real element to attach to rather than a
              // literal zero-by-zero one.
              SizedBox(
                width: 1,
                height: 1,
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: _controller,
                    focusNode: _node,
                    enabled: widget.enabled,
                    autofocus: widget.autoFocus,
                    keyboardType: widget.keyboardType,
                    textInputAction: TextInputAction.done,
                    // No `maxLength` here on purpose: Flutter's own
                    // length-limiting formatter, enforced ahead of
                    // `onChanged`, was what made backspace unreliable once
                    // the field was already at `widget.length` characters
                    // (see class doc comment). The limit is enforced
                    // entirely in `_onChanged` below instead, which already
                    // truncates anything longer than `widget.length`.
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
                  // The box that currently holds the caret -- this is the
                  // one that gets the focus ring, so the ring tracks the
                  // REAL selection (wherever the student tapped or moved
                  // to), not just "wherever typing would append next". A
                  // bare `value.length` here is what made the ring (and
                  // therefore the apparent "active" box) always jump to the
                  // end even after tapping an earlier box to fix it -- it
                  // never reflected where editing would actually happen.
                  final caret = _controller.selection.isValid
                      ? _controller.selection.baseOffset
                      : value.length;
                  final activeIndex = caret < 0
                      ? value.length.clamp(0, n - 1)
                      : caret.clamp(0, n - 1);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < n; i++) ...[
                        if (i > 0) SizedBox(width: spacing),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          // Tapping any individual box moves the caret
                          // there, so a student can go back and forth and
                          // correct one character without clearing or
                          // retyping the rest.
                          onTap: () => _focusAt(i),
                          child: _CodeBoxDisplay(
                            char: i < value.length ? value[i] : '',
                            size: Size(boxWidth, boxHeight),
                            fontSize: fontSize,
                            focused: _node.hasFocus && i == activeIndex,
                            error: widget.error,
                          ),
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