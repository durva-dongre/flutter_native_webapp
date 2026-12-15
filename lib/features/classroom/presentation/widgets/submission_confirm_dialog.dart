import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_text.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_tonal_button.dart';

/// "Check your work before sending" (Figma M-S-03): a close button, the activity
/// title above the heading, the photo or video, a tag that says it is the right
/// kind, "Send to TAP Buddy" and "Change file". Padding 16, gap 16.
class SubmissionConfirmDialog extends StatelessWidget {
  const SubmissionConfirmDialog({
    super.key,
    required this.title,
    required this.bytes,
    required this.isVideo,
    required this.onSend,
    required this.onChange,
    required this.onClose,
    this.wide = false,
  });

  /// Desktop (Figma S-03): 720 wide, padding 24/32/32, gap 20, a 360 high
  /// preview, 80 high buttons.
  final bool wide;

  /// The activity's name, in capitals above the heading.
  final String title;
  final Uint8List? bytes;
  final bool isVideo;
  final VoidCallback onSend;
  final VoidCallback onChange;

  /// The close button: back to the chat without sending.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    if (wide) return _wideBody(context, bytes);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              // The close button stays at the top if the heading wraps.
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  key: const ValueKey('preview-close'),
                  onTap: onClose,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEEEF1),
                      shape: BoxShape.circle,
                    ),
                    child: const AppIcon(AppIcons.close),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption(
                            color: const Color(0xFF3E3EA8),
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.classCheckBeforeSending,
                          style: AppText.heading(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  color: const Color(0xFFEEEEF1),
                  child: isVideo || bytes == null
                      ? Icon(
                          isVideo
                              ? Icons.play_circle_fill_rounded
                              : Icons.image_outlined,
                          size: 54,
                          color: AppTheme.buttonColor,
                        )
                      : Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // The tag fits its text (Figma "Format check").
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                key: const ValueKey('format-tag'),
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE4F5EA),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppIcon(
                      AppIcons.successSolid,
                      size: 18,
                      color: AppTheme.successGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isVideo
                          ? context.l10n.classRightVideo
                          : context.l10n.classRightPhoto,
                      style: AppText.label(color: const Color(0xFF1F7A49)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppPrimaryButton(
              label: context.l10n.classSendToBuddy,
              onPressed: onSend,
              tall: true,
            ),
            const SizedBox(height: 16),
            AppTonalButton(
              label: context.l10n.classChangeFile,
              onPressed: onChange,
              height: 56,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(BuildContext context) => Container(
    key: const ValueKey('format-tag'),
    padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
    decoration: BoxDecoration(
      color: const Color(0xFFE4F5EA),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon(
          AppIcons.successSolid,
          size: 18,
          color: AppTheme.successGreen,
        ),
        const SizedBox(width: 8),
        Text(
          isVideo ? context.l10n.classRightVideo : context.l10n.classRightPhoto,
          style: AppText.caption(
            color: const Color(0xFF1F7A49),
          ).copyWith(fontWeight: FontWeight.w500),
        ),
      ],
    ),
  );

  // Figma S-03 (2189:11415).
  Widget _wideBody(BuildContext context, Uint8List? bytes) {
    const accent = Color(0xFF3E3EA8);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption(
                          color: accent,
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                      Text(
                        context.l10n.classCheckBeforeSending,
                        style: AppText.heading().copyWith(
                          fontSize: 22,
                          height: 32 / 22,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const ValueKey('preview-close'),
                  onTap: onClose,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEEEF1),
                      shape: BoxShape.circle,
                    ),
                    child: const AppIcon(AppIcons.close),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                key: const ValueKey('preview-box'),
                height: 360,
                color: const Color(0xFFEEEEF1),
                alignment: Alignment.center,
                child: isVideo || bytes == null
                    ? Icon(
                        isVideo
                            ? Icons.play_circle_fill_rounded
                            : Icons.image_outlined,
                        size: 54,
                        color: AppTheme.buttonColor,
                      )
                    : Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 20),
            Align(alignment: Alignment.centerLeft, child: _tag(context)),
            const SizedBox(height: 20),
            AppPrimaryButton(
              label: context.l10n.classSendToBuddy,
              onPressed: onSend,
              desktop: true,
              labelStyle: AppText.label(
                color: Colors.white,
              ).copyWith(fontSize: 18, height: 24 / 18),
            ),
            const SizedBox(height: 16),
            AppTonalButton(
              label: context.l10n.classChangeFile,
              onPressed: onChange,
              height: 80,
              desktop: true,
            ),
          ],
        ),
      ),
    );
  }
}
