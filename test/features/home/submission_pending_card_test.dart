import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/home/presentation/widgets/submission_pending_card.dart';

/// R-4 and R-68: after the work is sent, Home shows "submission pending". The
/// student leaves the app and waits. The text does not change with time (the
/// Figma has no "taking longer" text).
Future<void> _pump(
  WidgetTester tester, {
  bool ready = false,
  VoidCallback? onOpen,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SubmissionPendingCard(
              courseDisplay: 'Science',
              unitName: 'Glowing LED Card',
              ready: ready,
              onOpen: onOpen,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('waiting: says TAP Buddy is looking at the work', (tester) async {
    await _pump(tester);
    expect(find.text('Glowing LED Card'), findsOneWidget);
    expect(find.text('Pending: Feedback'), findsOneWidget);
    expect(find.textContaining('I am looking at your work'), findsOneWidget);
    expect(find.textContaining('longer than expected'), findsNothing);
  });

  testWidgets('it has no button, and no technical text', (tester) async {
    await _pump(tester);
    expect(find.text('Check again'), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });

  // Product team (16 Dec): the exact words of the waiting text. Points come only
  // for correct work (R-75), and the old line "Points will be provided after
  // feedback" is gone.
  testWidgets('waiting: the product team text, points only for correct work', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      find.text(
        'I am looking at your work. Please wait, and come back later to read '
        'my thoughts.\n\nRemember: You will only get points if you share '
        'correct work.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Points will be provided after feedback'),
      findsNothing,
    );
  });

  // Product team (16 Dec): the exact words of the ready card and its button.
  testWidgets('ready: the product team text, and "Read Now" opens it', (
    tester,
  ) async {
    var opened = 0;
    await _pump(tester, ready: true, onOpen: () => opened++);

    expect(
      find.text('Hi champ, I saw your work! Click below to read what I think'),
      findsOneWidget,
    );
    expect(find.textContaining('Your feedback is ready'), findsNothing);
    expect(find.text('Pending: Feedback'), findsNothing);
    expect(find.text('Check again'), findsNothing);
    expect(find.text('See feedback'), findsNothing);

    await tester.tap(find.text('Read Now'));
    expect(opened, 1);
  });
}
