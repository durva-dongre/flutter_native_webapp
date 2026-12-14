import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/domain/learning_progress/activity_models.dart';
import 'package:tapapp/domain/learning_progress/classroom_progress_stage.dart';
import 'package:tapapp/domain/learning_progress/home_dashboard_provider.dart';
import 'package:tapapp/features/home/presentation/home_screen.dart';
import 'package:tapapp/features/home/presentation/widgets/home_buddy_art.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

/// Figma desktop F2-01 (1440): the header with the co-brand lockup, the card
/// 572 wide with the ghost card behind it and TAP Buddy 329 x 667 beside it,
/// and the 110 wide bottom bar items.
Future<void> _pump(
  WidgetTester tester,
  Size size, {
  ClassroomProgressStage stage = ClassroomProgressStage.watchVideo,
  bool videoDone = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(path: AppRoutes.home, builder: (_, _) => const HomeScreen()),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        learningDashboardProvider.overrideWith(
          (ref) async => LearningDashboard(
            progress: LearningProgress(
              studentName: 'Aarav',
              points: 3,
              videoDone: videoDone,
              submissionDone: false,
              quizDone: false,
              classroomStage: stage,
            ),
            unit: CourseUnit(
              courseDisplay: 'Coding',
              unitName: 'Get Ready For ScratchJr',
              thumbnailUrl: '',
            ),
            hasEnrollment: true,
          ),
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('desktop: TAP Buddy stands beside the card, 329 x 667', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 1024));
    final buddy = tester.getRect(find.byType(HomeBuddyArt));
    expect([buddy.width.round(), buddy.height.round()], [329, 667]);
    final card = tester.getRect(find.byKey(const ValueKey('activity-card')));
    expect(card.width, 572);
    expect(buddy.left - card.right, 22, reason: 'the gap in the design');
    expect(buddy.center.dy, closeTo(card.center.dy, 12), reason: 'centred');
  });

  testWidgets('desktop: the card behind is 20 up and 20 to the right', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 1024));
    final card = tester.getRect(find.byKey(const ValueKey('activity-card')));
    final ghost = tester.getRect(find.byKey(const ValueKey('card-ghost')));
    expect(ghost.size, card.size);
    expect(ghost.left - card.left, 20);
    expect(card.top - ghost.top, 20);
  });

  testWidgets('desktop: the header has the Figma greeting, pill and button', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 1024));
    expect(find.text('Hi Aarav 👋'), findsOneWidget);
    expect(find.text('3 Points'), findsOneWidget);
    expect(find.text('Ask TAP Buddy'), findsOneWidget);
    expect(find.text('Ask TAP'), findsNothing);
    final button = find.ancestor(
      of: find.text('Ask TAP Buddy'),
      matching: find.byType(FilledButton),
    );
    expect(tester.getSize(button).height, 48);
    expect(
      tester.getSize(find.byKey(const ValueKey('logo-tile-gov'))),
      const Size(75, 52),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('logo-tile-tap'))),
      const Size(86, 53),
    );
    // The container is 1200 wide, centred.
    final line = tester.getRect(find.byKey(const ValueKey('header-divider')));
    expect(line.width, 1200 - 64);
    expect(line.center.dx, 720);
  });

  testWidgets('desktop: the bottom bar items are 110 wide, 160 apart', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 1024));
    final items = find.byWidgetPredicate(
      (w) => w is Container && w.constraints?.maxWidth == 110,
    );
    expect(items, findsNWidgets(3));
    final a = tester.getRect(items.at(0));
    final b = tester.getRect(items.at(1));
    expect(b.left - a.right, 160);
  });

  // Every stage looks like the start page on desktop: same picture, same size.
  // (The done screen, unitCompleted, has its own layout: no frame for it yet.)
  for (final stage in ClassroomProgressStage.values.where(
    (s) => s != ClassroomProgressStage.unitCompleted,
  )) {
    testWidgets('desktop: stage ${stage.name} has the same buddy and card', (
      tester,
    ) async {
      await _pump(
        tester,
        const Size(1440, 1024),
        stage: stage,
        videoDone: true,
      );
      final art = tester.widget<HomeBuddyArt>(find.byType(HomeBuddyArt));
      expect(art.stage, LearningStage.startActivity);
      expect(art.maxHeight, 667);
      expect(
        tester.getSize(find.byKey(const ValueKey('activity-card'))).width,
        572,
      );
    });
  }

  testWidgets('phone: no buddy beside the card, "Ask TAP" stays', (
    tester,
  ) async {
    await _pump(tester, const Size(375, 812));
    expect(find.byType(HomeBuddyArt), findsNothing);
    expect(find.text('Ask TAP'), findsOneWidget);
    expect(find.text('Ask TAP Buddy'), findsNothing);
  });
}
