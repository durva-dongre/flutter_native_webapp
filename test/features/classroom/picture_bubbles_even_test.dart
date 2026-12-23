import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_results_cards.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_video_reward_card.dart';
import 'package:tapapp/shared/text/emoji_text.dart';

/// Tester (9 Dec): the grey of a picture bubble was fatter on the left than on
/// the right. Every bubble that holds a picture must have the same grey on both
/// sides. (The quiz art bubble is checked in quiz_art_bubble_test.dart.)
void main() {
  Widget wrap(Widget child) => ProviderScope(
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: child,
        ),
      ),
    ),
  );

  testWidgets('the video reward bubbles: same grey left and right', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      wrap(
        const ClassVideoRewardCard(
          image: 'assets/class-screen/10Points.png',
          text: 'Wow! You just earned 10 points\n\nNow do the activity',
        ),
      ),
    );
    // The picture bubble.
    final pic = tester.getRect(find.byKey(const ValueKey('reward-picture')));
    final bubble = tester.getRect(
      find
          .ancestor(
            of: find.byKey(const ValueKey('reward-picture')),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(pic.left - bubble.left, bubble.right - pic.right);
    // The text bubble: the same padding on both sides (it was 16 and 14).
    final textBubble = tester.widget<Container>(
      find
          .ancestor(
            of: find.byType(EmojiText),
            matching: find.byType(Container),
          )
          .first,
    );
    final p = textBubble.padding! as EdgeInsets;
    expect(p.left, p.right);
  });

  testWidgets('the YOU WON card: the picture is in the middle', (tester) async {
    await tester.pumpWidget(
      wrap(
        ClassYouWonCard(
          image: 'assets/class-screen/you-won.png',
          label: 'Activity Points',
          points: 50,
          buttonLabel: 'Continue',
          onContinue: () {},
        ),
      ),
    );
    await tester.pump();
    final pic = tester.getRect(find.byType(Image));
    final bubble = tester.getRect(
      find
          .ancestor(of: find.byType(Image), matching: find.byType(Container))
          .first,
    );
    expect(pic.center.dx, closeTo(bubble.center.dx, 1));
  });
}
