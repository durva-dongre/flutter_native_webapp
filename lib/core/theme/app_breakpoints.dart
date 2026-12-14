import 'package:flutter/widgets.dart';

/// The Figma file has two sizes: mobile (375) and desktop (1440). A window at
/// least [wide] px across gets the desktop design.
// shortcut: one breakpoint, no tablet design exists. Add a second one only if
// the product team draws a tablet size. Older screens still use their own
// width checks; move them here when a task touches them.
class AppBreakpoints {
  const AppBreakpoints._();

  static const double wide = 1024;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wide;
}
