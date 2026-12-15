import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class ClassCardShell extends StatelessWidget {
  const ClassCardShell({required this.child, this.wide = false, super.key});

  final Widget child;

  /// Desktop task card (Figma S-01): at most 800 wide, radius 20.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.classroomMessageSurface,
        borderRadius: BorderRadius.circular(wide ? 20 : 16),
        border: Border.all(color: AppTheme.classroomMessageSurface),
      ),
      child: child,
    );
    if (!wide) return box;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: box,
      ),
    );
  }
}
