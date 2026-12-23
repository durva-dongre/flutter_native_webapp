import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The dashed frame around "Add my work" (design M-S-01). Red when the file was
/// wrong (M-S-05).
class DashedUploadBox extends StatelessWidget {
  const DashedUploadBox({
    super.key,
    required this.child,
    this.error = false,
    this.wide = false,
    this.neutral = false,
    this.minHeight = 0,
  });

  final Widget child;
  final bool error;

  /// Desktop (Figma S-01 and S-05): radius 20, a 2 px stroke, soft red when wrong.
  final bool wide;

  /// Gallery share prompt (Figma 2189:13198): grey 1.5 px dashes #C3C3CC, radius
  /// 20, white, 32 above and below.
  final bool neutral;

  /// Desktop S-01 and S-02: the box is 316 high, so it does not jump when a file
  /// is dragged over it.
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(error: error, wide: wide, neutral: neutral),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        alignment: minHeight > 0 ? Alignment.center : null,
        decoration: BoxDecoration(
          color: error
              ? (wide ? const Color(0xFFFAE6E6) : const Color(0xFFFBE9E7))
              : (wide || neutral ? Colors.white : null),
          borderRadius: BorderRadius.circular(wide || neutral ? 20 : 16),
        ),
        // Figma "Submission Drop Zone": 26 at the sides, about 34 above and below.
        // Desktop: 32 at the sides, 24 above and below.
        padding: neutral
            ? const EdgeInsets.symmetric(vertical: 32)
            : wide
            ? const EdgeInsets.symmetric(horizontal: 32, vertical: 24)
            : const EdgeInsets.symmetric(horizontal: 26, vertical: 32),
        child: child,
      ),
    );
  }
}

/// The round badge with the upload arrow, at the top of the box (Figma, 56).
class UploadBadge extends StatelessWidget {
  const UploadBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xFFE8E8FB),
      shape: BoxShape.circle,
    ),
    child: const Icon(
      Icons.upload_rounded,
      size: 24,
      color: AppTheme.buttonColor,
    ),
  );
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({
    required this.error,
    required this.wide,
    required this.neutral,
    this.color,
  });

  final bool error;
  final bool wide;
  final bool neutral;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color =
          color ??
          (error
              ? (wide ? const Color(0xFFD64B4B) : AppTheme.dangerText)
              : neutral
              ? const Color(0xFFC3C3CC)
              : (wide ? const Color(0xFFB9B9F2) : const Color(0xFFB9B3F0)))
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide && !neutral ? 2 : 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(wide || neutral ? 20 : 16),
        ),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter old) =>
      old.error != error ||
      old.wide != wide ||
      old.neutral != neutral ||
      old.color != color;
}

/// Desktop, a file dragged over the page (Figma S-02 "Submission Drop Zone",
/// Drag-over): a solid frame, a white badge and "Drop it here".
class DropHereBox extends StatelessWidget {
  const DropHereBox({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 316),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    decoration: BoxDecoration(
      color: const Color(0xFFE8E8FB),
      border: Border.all(color: AppTheme.buttonColor, width: 2),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.upload_rounded,
            size: 28,
            color: AppTheme.buttonColor,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 22,
            height: 32 / 22,
            fontWeight: FontWeight.w600,
            color: Color(0xFF3E3EA8),
          ),
        ),
      ],
    ),
  );
}

/// Desktop, a file dragged over the page (Figma S-02 "Chat drop highlight"): the
/// whole chat column gets a dashed accent frame and a light accent fill. It lets
/// taps through.
class ChatDropHighlight extends StatelessWidget {
  const ChatDropHighlight({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _DashedBorderPainter(
        error: false,
        wide: true,
        neutral: false,
        color: AppTheme.buttonColor,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0x145B5BD6), // #5B5BD6 at 8%
          borderRadius: BorderRadius.circular(20),
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}
