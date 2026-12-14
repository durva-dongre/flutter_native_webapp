import '../../../domain/progress/app_config_provider.dart';
import '../../../shared/ask_tap/ask_tap_sheet.dart';
import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/learning_progress/activity_models.dart';
import '../../../domain/learning_progress/home_dashboard_provider.dart';
import '../../../shared/text/first_name.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/app_nav.dart';
import '../../../shared/widgets/load_error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import 'widgets/completed_card.dart';
import 'widgets/home_buddy_art.dart';
import 'widgets/quiz_pending_card.dart';
import 'widgets/send_project_card.dart';
import 'widgets/start_activity_card.dart';
import 'widgets/submission_pending_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(learningDashboardProvider);

    return AppNav(
      child: Scaffold(
        // Figma F2-01 (desktop) has a #F7F7F8 page behind the white container.
        backgroundColor: AppBreakpoints.isWide(context)
            ? const Color(0xFFF7F7F8)
            : const Color(0xFFF4F4F6),
        body: dashboardAsync.when(
          loading: () => const LoadingView(),
          error: (err, stack) => LoadErrorView(
            error: err,
            onRetry: () => ref.invalidate(learningDashboardProvider),
          ),
          data: (dashboard) => _HomeDashboard(
            dashboard: dashboard,
            onContinue: () => context.go(AppRoutes.classroom),
          ),
        ),
      ),
    );
  }
}

class _HomeDashboard extends StatelessWidget {
  final LearningDashboard dashboard;
  final VoidCallback onContinue;

  const _HomeDashboard({required this.dashboard, required this.onContinue});

  @override
  Widget build(BuildContext context) {
    final progress = dashboard.progress;
    final stage = dashboard.showCompletionCelebration || dashboard.unit == null
        ? LearningStage.completed
        : dashboard.stage;
    final unit = dashboard.unit;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        // The desktop design (Figma F2-01): a 1200 container, 32 at the sides.
        final desktop = AppBreakpoints.isWide(context);
        final horizontalPadding = switch (constraints.maxWidth) {
          >= 980 => 24.0,
          >= 640 => 20.0,
          _ => 16.0,
        };

        return SafeArea(
          bottom: false,
          child: Center(
            child: Container(
              width: double.infinity,
              height: double.infinity,
              constraints: BoxConstraints(maxWidth: desktop ? 1200 : 1060),
              color: Colors.white,
              child: Column(
                children: [
                  AppHeader(
                    title: context.l10n.homeTitle,
                    studentName: progress.studentName,
                    points: progress.points,
                    showStudentSummary: true,
                    onAskTap: () => showAskTapSheet(
                      context,
                      studentName: progress.studentName,
                      screen: 'home',
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: desktop
                          ? const EdgeInsets.fromLTRB(32, 24, 32, 16)
                          : EdgeInsets.fromLTRB(
                              horizontalPadding,
                              isWide ? 56 : 16,
                              horizontalPadding,
                              34,
                            ),
                      child: !dashboard.hasEnrollment
                          ? const _NoEnrollmentState()
                          : _StageContent(
                              stage: stage,
                              unit: unit,
                              isWide: isWide,
                              completionPoints: dashboard.completionPoints,
                              name: firstName(progress.studentName),
                              onContinue: dashboard.showCompletionCelebration
                                  ? onContinue
                                  : null,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NoEnrollmentState extends StatelessWidget {
  const _NoEnrollmentState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          const Icon(Icons.school_outlined, size: 48, color: Color(0xFFB9BBC8)),
          const SizedBox(height: 16),
          Text(
            context.l10n.homeCourseNotReady,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _StageContent extends StatelessWidget {
  final LearningStage stage;
  final CourseUnit? unit;
  final bool isWide;
  final int completionPoints;
  final String name;
  final VoidCallback? onContinue;

  const _StageContent({
    required this.stage,
    required this.unit,
    required this.isWide,
    required this.completionPoints,
    required this.name,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    if (unit == null || stage == LearningStage.completed) {
      return _CompletedStage(
        unit: unit,
        isWide: isWide,
        points: completionPoints,
        name: name,
        onContinue: onContinue,
      );
    }

    final card = _ActiveCard(stage: stage, unit: unit!);
    if (AppBreakpoints.isWide(context)) {
      return _DesktopActive(card: card);
    }
    // Figma M-F2-01: the card alone, with no TAP Buddy picture under it.
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isWide ? 520 : 430),
        child: card,
      ),
    );
  }
}

class _CompletedStage extends StatelessWidget {
  final CourseUnit? unit;
  final bool isWide;
  final int points;
  final String name;
  final VoidCallback? onContinue;

  const _CompletedStage({
    required this.unit,
    required this.isWide,
    required this.points,
    required this.name,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final card = CompletedCard(
      points: points,
      name: name,
      onContinue: onContinue,
    );

    if (!isWide) {
      return Column(
        children: [
          HomeBuddyArt(stage: LearningStage.completed, maxHeight: 220),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: card,
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Flexible(
          flex: 5,
          child: Align(
            alignment: Alignment.topRight,
            child: HomeBuddyArt(stage: LearningStage.completed, maxHeight: 270),
          ),
        ),
        const SizedBox(width: 36),
        Flexible(
          flex: 8,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: card,
          ),
        ),
        const SizedBox(width: 36),
        const Flexible(
          flex: 5,
          child: Align(
            alignment: Alignment.topLeft,
            child: HomeBuddyArt(stage: LearningStage.completed, maxHeight: 270),
          ),
        ),
      ],
    );
  }
}

class _ActiveCard extends ConsumerWidget {
  final LearningStage stage;
  final CourseUnit unit;

  const _ActiveCard({required this.stage, required this.unit});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // What the activity can earn, from the server's point rules. Without them
    // (an older config, or no network) the card shows no points.
    final points = ref
        .watch(appConfigProvider)
        .valueOrNull
        ?.rules
        .activityPoints(quizQuestions: unit.quizQuestions);
    return switch (stage) {
      LearningStage.startActivity => StartActivityCard(
        courseDisplay: unit.courseDisplay,
        unitName: unit.unitName,
        thumbnailUrl: unit.thumbnailUrl,
        points: points,
        onStart: () => context.go(AppRoutes.classroom),
      ),
      LearningStage.sendProject => SendProjectCard(
        courseDisplay: unit.courseDisplay,
        unitName: unit.unitName,
        thumbnailUrl: unit.thumbnailUrl,
        points: points,
        onSend: () => context.go(AppRoutes.classroom),
      ),
      LearningStage.quizPending => QuizPendingCard(
        courseDisplay: unit.courseDisplay,
        unitName: unit.unitName,
        thumbnailUrl: unit.thumbnailUrl,
        points: points,
        onStartQuiz: () => context.go(AppRoutes.classroom),
      ),
      LearningStage.submissionPending => SubmissionPendingCard(
        courseDisplay: unit.courseDisplay,
        unitName: unit.unitName,
        thumbnailUrl: unit.thumbnailUrl,
        points: points,
      ),
      LearningStage.feedbackReady => SubmissionPendingCard(
        courseDisplay: unit.courseDisplay,
        unitName: unit.unitName,
        thumbnailUrl: unit.thumbnailUrl,
        points: points,
        ready: true,
        onOpen: () => context.go(AppRoutes.classroom),
      ),
      // `completed` is drawn by _CompletedStage, never as an active card.
      LearningStage.completed => const SizedBox.shrink(),
    };
  }
}

/// Figma desktop F2-01: a 572 wide card with TAP Buddy beside it, 22 apart, the
/// two centred on each other. Every stage (start, send, quiz, waiting) looks the
/// same on desktop: the same 329 x 667 picture, only the card text changes
/// (product team, 14 Dec).
class _DesktopActive extends StatelessWidget {
  const _DesktopActive({required this.card});

  final Widget card;

  @override
  Widget build(BuildContext context) => Center(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 572, child: card),
        const SizedBox(width: 22),
        // A fixed width keeps the card from moving when the picture has loaded.
        const SizedBox(
          width: 329,
          child: HomeBuddyArt(
            stage: LearningStage.startActivity,
            maxHeight: 667,
          ),
        ),
      ],
    ),
  );
}
