import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_breakpoints.dart';
import '../../../../l10n/l10n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/app_icon.dart';

/// The bubble with the photo (or video) the student sent, in the thread under
/// "I made this" (design M-C19). Like the student's other bubbles it is green
/// (Figma bubble-user), with the double tick of a sent message at the photo's
/// bottom right corner.
class ClassSubmittedPreview extends StatelessWidget {
  const ClassSubmittedPreview({
    super.key,
    required this.bytes,
    required this.isVideo,
    this.progress,
  });

  final Uint8List? bytes;
  final bool isVideo;

  /// While the file uploads: 0 to 1. Null (or a null value) shows no line.
  final ValueListenable<double?>? progress;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    final wide = AppBreakpoints.isWide(context);
    // Figma C19 (desktop): 440 wide, padding 16/12, a 408 square photo, corners
    // 20/20/20/1, the tick 24. Figma S-04 (sending): 312 wide, padding 8.
    final sending = progress?.value != null;
    final bubble = Container(
      key: const ValueKey('photo-bubble'),
      width: wide ? (sending ? 312 : 440) : null,
      padding: wide && !sending
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
          : const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFE4F5EA),
        borderRadius: wide
            ? const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(1),
              )
            : BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: wide ? (sending ? 200 : 408) : 260,
                  ),
                  child: isVideo || bytes == null
                      ? Container(
                          height: 140,
                          width: double.infinity,
                          color: Colors.white,
                          child: Icon(
                            isVideo
                                ? Icons.videocam_rounded
                                : Icons.image_outlined,
                            size: 40,
                            color: AppTheme.imagePlaceholder,
                          ),
                        )
                      : Image.memory(
                          bytes,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            height: 140,
                            color: Colors.white,
                            child: const Icon(
                              Icons.image_outlined,
                              size: 40,
                              color: AppTheme.imagePlaceholder,
                            ),
                          ),
                        ),
                ),
              ),
              Positioned(
                right: wide ? 8 : 6,
                bottom: wide ? 8 : 6,
                child: AppIcon(
                  AppIcons.checkDouble,
                  size: wide ? 24 : 16,
                  color: Color(0xFFC3C3CC), // Figma border-strong
                ),
              ),
            ],
          ),
          if (progress != null)
            ValueListenableBuilder<double?>(
              valueListenable: progress!,
              builder: (context, value, _) => value == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(2, 8, 2, 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: value,
                              minHeight: wide ? 6 : 4,
                              color: AppTheme.buttonColor,
                              backgroundColor: wide
                                  ? const Color(0xFFDEDEE3)
                                  : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.l10n.classSendingPercent(
                              (value * 100).round(),
                            ),
                            style: TextStyle(
                              fontSize: wide ? 14 : 12,
                              color: wide ? AppTheme.subheadingColor : null,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
        ],
      ),
    );
    return wide
        ? Align(alignment: Alignment.centerRight, child: bubble)
        : bubble;
  }
}
