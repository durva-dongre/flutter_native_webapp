import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/home/presentation/widgets/quiz_pending_card.dart';
import 'package:tapapp/features/home/presentation/widgets/send_project_card.dart';
import 'package:tapapp/features/home/presentation/widgets/submission_pending_card.dart';
import 'package:tapapp/shared/widgets/app_primary_button.dart';

/// Product team (8 Dec, issues 4, 7 and 17): the Home card v2. A status pill
/// ("Pending: Submission") above the title, the points of the activity under it,
/// the button last. v1 has no timer, so there is no "2 days left" pill. The
/// waiting card has no "Check again": it checks by itself.
Future<void> _pump(WidgetTester tester, Widget card) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: card)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('send: status pill above the title, points under it', (
    tester,
  ) async {
    await _pump(
      tester,
      SendProjectCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
        points: 40,
        onSend: () {},
      ),
    );
    expect(find.text('Pending: Submission'), findsOneWidget);
    expect(find.text('To do: Send project'), findsNothing);
    expect(find.text('+40 points'), findsOneWidget);
    final pill = tester.getTopLeft(find.text('Pending: Submission')).dy;
    final title = tester.getTopLeft(find.text('Glowing LED Card')).dy;
    final points = tester.getTopLeft(find.text('+40 points')).dy;
    expect(pill < title && title < points, isTrue);
    expect(find.textContaining('days'), findsNothing, reason: 'no timer in v1');
  });

  testWidgets('quiz: status pill and points', (tester) async {
    await _pump(
      tester,
      QuizPendingCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
        points: 40,
        onStartQuiz: () {},
      ),
    );
    expect(find.text('Pending: Quiz'), findsOneWidget);
    expect(find.text('+40 points'), findsOneWidget);
  });

  testWidgets('points not known: no points pill', (tester) async {
    await _pump(
      tester,
      SendProjectCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
        onSend: () {},
      ),
    );
    expect(find.textContaining('points'), findsNothing);
  });

  testWidgets('waiting: no button at all', (tester) async {
    await _pump(
      tester,
      const SubmissionPendingCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
      ),
    );
    expect(find.text('Pending: Feedback'), findsOneWidget);
    expect(find.byType(AppPrimaryButton), findsNothing);
    expect(find.text('Check again'), findsNothing);
  });

  testWidgets('ready: the button opens the feedback', (tester) async {
    await _pump(
      tester,
      SubmissionPendingCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
        ready: true,
        onOpen: () {},
      ),
    );
    expect(find.text('Read Now'), findsOneWidget);
  });

  // Tester (9 Dec, hime.png): the waiting card had no points pill either.
  testWidgets('waiting: the points pill is under the title', (tester) async {
    await _pump(
      tester,
      const SubmissionPendingCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
        points: 40,
      ),
    );
    expect(find.text('+40 points'), findsOneWidget);
    final title = tester.getTopLeft(find.text('Glowing LED Card')).dy;
    final points = tester.getTopLeft(find.text('+40 points')).dy;
    expect(title < points, isTrue);
    expect(find.byType(AppPrimaryButton), findsNothing);
  });

  testWidgets('ready: the points pill shows too', (tester) async {
    await _pump(
      tester,
      SubmissionPendingCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
        points: 40,
        ready: true,
        onOpen: () {},
      ),
    );
    expect(find.text('+40 points'), findsOneWidget);
  });

  testWidgets('waiting, points not known: no pill', (tester) async {
    await _pump(
      tester,
      const SubmissionPendingCard(
        courseDisplay: 'S',
        unitName: 'Glowing LED Card',
      ),
    );
    expect(find.textContaining('+'), findsNothing);
  });
}
