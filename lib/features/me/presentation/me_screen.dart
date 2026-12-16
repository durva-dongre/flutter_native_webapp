import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/auth/auth_provider.dart';
import '../../../domain/auth/redeemed_student.dart';
import '../../../domain/learner/learner_state_provider.dart';
import '../../../domain/learning_progress/activity_cta.dart';
import '../../../domain/learning_progress/activity_models.dart';
import '../../../domain/learning_progress/home_dashboard_provider.dart';
import '../../../domain/me/me_provider.dart';
import '../../../domain/learning_progress/resend_on_open.dart';
import '../../../domain/me/my_projects.dart';
import '../../../domain/profile/profile_provider.dart';
import '../../../domain/progress/app_config_provider.dart';
import '../../../domain/progress/progress_models.dart';
import '../../../shared/widgets/app_nav.dart';
import '../../../shared/widgets/settings_sheet.dart';
import '../../../shared/widgets/load_error_view.dart';
import '../../../shared/widgets/loading_view.dart';
import '../../../shared/widgets/profile_switcher.dart';
import 'me_view.dart';
import 'project_sheet.dart';

/// The Me tab (R-7). It replaces the old Passport and Profile screens.
class MeScreen extends ConsumerWidget {
  const MeScreen({this.editor, super.key});

  /// Desktop (Figma ME-03): replaces the profile card with the edit form.
  final Widget? editor;

  Future<void> _switchTo(
    BuildContext context,
    WidgetRef ref,
    RedeemedStudent student,
  ) async {
    try {
      final repository = await ref.read(magicLinkRepositoryProvider.future);
      await repository.switchStudent(student.studentId);
      ref.invalidate(activeProfileProvider);
      ref.invalidate(learnerStateDataProvider(student.studentId));
      ref.invalidate(learningDashboardProvider);
      ref.invalidate(meDataProvider);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      // The new student's activity is on Home.
      context.go(AppRoutes.home);
    } catch (e) {
      debugPrint('Failed to switch profile: $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.switchProfileFailed)));
    }
  }

  void _showSwitchDialog(BuildContext context, WidgetRef ref, String? active) {
    showSwitchProfileSheet(
      context,
      activeLearnerId: active,
      onProfileSelected: (s) => _switchTo(context, ref, s),
    );
  }

  /// One sheet with everything about a project (design M-ME-01, product team
  /// 8 Dec): no second page. "Send again" opens the activity at "Add your work".
  Future<void> _showProject(
    BuildContext context,
    WidgetRef ref,
    MyProject project,
    PointRules rules,
  ) {
    // The "Add your work" step of the activity (product team, 16 Dec). The
    // classroom reads this flag once, when it opens.
    void sendAgain() {
      ref.read(resendOnOpenProvider.notifier).state = true;
      context.go(AppRoutes.classroom);
    }

    if (AppBreakpoints.isWide(context)) {
      // Desktop (Figma ME-01 overlays): a centred 720 card on a dark scrim.
      return showDialog<void>(
        context: context,
        barrierColor: const Color(0x801C1C21),
        builder: (dialog) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.all(24),
          child: ProjectSheet(
            wide: true,
            project: project,
            rules: rules,
            onClose: () => Navigator.of(dialog).pop(),
            onSendAgain: () {
              Navigator.of(dialog).pop();
              sendAgain();
            },
          ),
        ),
      );
    }
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled:
          true, // as high as the window needs; the content scrolls
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) => ProjectSheet(
        project: project,
        rules: rules,
        onClose: () => Navigator.of(sheet).pop(),
        onSendAgain: () {
          Navigator.of(sheet).pop();
          sendAgain();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(meDataProvider);
    final activeId = ref.watch(activeProfileProvider).valueOrNull?.learnerId;
    final profileCount = ref.watch(linkRosterProvider).valueOrNull?.length ?? 0;
    // The start buttons follow the milestone, as on Home (product team, 7 Dec).
    // Until Home's answer is there, they say "Start Activity".
    final dashboard = ref.watch(learningDashboardProvider).valueOrNull;
    final inActivity =
        dashboard != null &&
        dashboard.unit != null &&
        dashboard.stage != LearningStage.completed;
    final l = context.l10n;
    final cta = inActivity
        ? activityCta(dashboard.stage, dashboard.feedback)
        : ActivityCta.start;
    final startLabel = switch (cta) {
      ActivityCta.start => null,
      ActivityCta.shareSubmission => l.meShareSubmission,
      ActivityCta.startQuiz => l.meStartQuiz,
      ActivityCta.checkFeedback => l.meCheckFeedback,
      ActivityCta.reshareSubmission => l.meReshareSubmission,
    };
    // Valid or not valid feedback comes first: the app keeps the student on that
    // activity until it is seen (R-68). So the next project cannot be started
    // yet, and has no bubble. The card says what to do.
    final canStartNext =
        cta != ActivityCta.checkFeedback &&
        cta != ActivityCta.reshareSubmission;

    return AppNav(
      child: Scaffold(
        // Figma M-ME-01 (product bug #3): white. Desktop F6: the card is white on grey.
        backgroundColor: AppBreakpoints.isWide(context)
            ? const Color(0xFFF7F7F8)
            : Colors.white,
        body: async.when(
          loading: () => const LoadingView(),
          error: (err, _) => LoadErrorView(
            error: err,
            onRetry: () => ref.invalidate(meDataProvider),
          ),
          data: (data) => SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: MeView(
                    studentName: data.studentName,
                    grade: data.grade,
                    school: data.school,
                    subject: data.subject,
                    points: data.points,
                    level: data.level,
                    projects: data.projects,
                    onSwitchProfile: () =>
                        _showSwitchDialog(context, ref, activeId),
                    onSettings: () =>
                        showSettingsSheet(context, name: data.studentName),
                    onEditProfile: () => context.go(AppRoutes.profile),
                    profilePanel: editor,
                    canSwitchProfile: profileCount >= 2,
                    startLabel: startLabel,
                    canStartNext: canStartNext,
                    // Into the activity, where the next step is (as the Home card).
                    onStartActivity: () => context.go(
                      inActivity ? AppRoutes.classroom : AppRoutes.home,
                    ),
                    onOpenProject: (p) => _showProject(
                      context,
                      ref,
                      p,
                      ref.read(appConfigProvider).valueOrNull?.rules ??
                          const PointRules(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
