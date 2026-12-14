import 'package:flutter/material.dart';

/// The Home card with the Figma "ghost card" behind it (M-F2-01): a card 12 in
/// from each side that shows 10 px above the main card, so there looks to be a
/// next activity. Both have radius 20 and a 1 px border (#DEDEE3). The ghost is
/// inside the width of the card (it used to be shifted right and stuck out past
/// the edge of the screen, product bug #28).
class CardDeckWrapper extends StatelessWidget {
  final Widget child;

  const CardDeckWrapper({super.key, required this.child, this.wide = false});

  /// Desktop (Figma F2-01): the card behind is the same size, 20 up and 20 to
  /// the right of the main card, instead of a strip 12 in from each side.
  final bool wide;

  static const _border = Color(0xFFDEDEE3);

  static BoxDecoration _decoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: _border),
  );

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -20,
              left: 20,
              right: -20,
              bottom: 20,
              child: Container(
                key: const ValueKey('card-ghost'),
                decoration: _decoration(),
              ),
            ),
            Container(
              key: const ValueKey('activity-card'),
              decoration: _decoration(),
              child: child,
            ),
          ],
        ),
      );
    }
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 12,
          right: 12,
          height: 60,
          child: Container(
            key: const ValueKey('card-ghost'),
            decoration: _decoration(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Container(
            key: const ValueKey('activity-card'),
            decoration: _decoration(),
            child: child,
          ),
        ),
      ],
    );
  }
}
