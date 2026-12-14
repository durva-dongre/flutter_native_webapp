import 'package:flutter/material.dart';

import '../../core/theme/app_breakpoints.dart';

/// The page of the F1 sign-in screens, mobile and desktop (Figma M-F1 and F1).
/// Mobile: 16 / 12 / 16 / 24 padding, the logos, then [child] 16 below.
/// Desktop: a 1200 container, 32 padding and 32 below the logos. Scrolls when the
/// window is short. [child] picks its own sizes with [AppBreakpoints.isWide].
class AuthFrame extends StatelessWidget {
  const AuthFrame({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wide = AppBreakpoints.isWide(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              // Desktop: 1200 plus the 24 side padding. Mobile: a phone width
              // (a window between the two sizes has no design).
              constraints: BoxConstraints(maxWidth: wide ? 1248 : 480),
              child: Padding(
                padding: wide
                    ? const EdgeInsets.symmetric(horizontal: 24, vertical: 32)
                    : const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Image.asset(
                          'assets/logos/gov-logo.png',
                          width: wide ? 97 : 56,
                          height: wide ? 99 : 57.261,
                        ),
                        Image.asset(
                          'assets/logos/tap_logo.png',
                          width: wide ? 275 : 150,
                          height: wide ? 65 : 35.543,
                        ),
                      ],
                    ),
                    SizedBox(height: wide ? 32 : 16),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
