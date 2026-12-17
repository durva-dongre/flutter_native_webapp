import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_submission_card.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// On a wide chat column (a tablet, or a narrow desktop) the "Congratulations"
/// card was full width but its picture and texts sat at the left.
void main() {
  testWidgets('the picture and the title are in the middle of the card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ClassSubmissionRewardCard(
            message: const ClassChatMessage(
              id: '1',
              stepId: 'AF-008',
              sender: ClassChatSender.bot,
              contentType: ClassChatContentType.text,
              data: {'studentName': 'Rajesh', 'points': 25},
            ),
          ),
        ),
      ),
    );
    final card = tester.getCenter(find.byKey(const ValueKey('reward-card')));
    final title = tester.getCenter(find.textContaining('Rajesh'));
    expect((title.dx - card.dx).abs(), lessThan(2));
    // Figma C19: the card is 480 wide, not the whole 700 of the column.
    expect(
      tester.getSize(find.byKey(const ValueKey('reward-card'))).width,
      480,
    );
  });
}
