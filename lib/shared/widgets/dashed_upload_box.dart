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
  });

  final Widget child;
  final bool error;

  /// Desktop (Figma S-01 and S-05): radius 20, a 2 px stroke, soft red when wrong.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(error: error, wide: wide),
      child: Container(
        decoration: BoxDecoration(
          color: error
              ? (wide ? const Color(0xFFFAE6E6) : const Color(0xFFFBE9E7))
              : (wide ? Colors.white : null),
          borderRadius: BorderRadius.circular(wide ? 20 : 16),
        ),
        // Figma "Submission Drop Zone": 26 at the sides, about 34 above and below.
        // Desktop: 32 at the sides, 24 above and below.
        padding: wide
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
  _DashedBorderPainter({required this.error, required this.wide});

  final bool error;
  final bool wide;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = error
          ? (wide ? const Color(0xFFD64B4B) : AppTheme.dangerText)
          : (wide ? const Color(0xFFB9B9F2) : const Color(0xFFB9B3F0))
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide ? 2 : 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(wide ? 20 : 16),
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
      old.error != error || old.wide != wide;
}
