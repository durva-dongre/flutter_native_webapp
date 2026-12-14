import 'package:flutter/material.dart';

/// The TAP Buddy picture on its round lavender background (Figma "Mascot").
/// Every size in the design has the same shape, so the picture is placed by
/// ratio: 160 on the picker, 240 on Welcome back, 262.8 and 438 on desktop.
class TapBuddyDisc extends StatelessWidget {
  const TapBuddyDisc({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFE6E6FF),
            shape: BoxShape.circle,
          ),
          child: SizedBox.expand(),
        ),
        Positioned(
          left: size * 0.26712,
          top: size * 0.1005,
          width: size * 0.49772,
          height: size * 0.8379,
          child: Image.asset(
            'assets/onboarding/hello_welcome.png',
            fit: BoxFit.fill,
          ),
        ),
      ],
    ),
  );
}
