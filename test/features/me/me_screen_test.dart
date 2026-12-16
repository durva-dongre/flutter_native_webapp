import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/domain/auth/auth_provider.dart';
import 'package:tapapp/domain/auth/magic_link_repository.dart';
import 'package:tapapp/domain/auth/redeemed_student.dart';
import 'package:tapapp/domain/learning_progress/activity_models.dart';
import 'package:tapapp/domain/learning_progress/classroom_progress_stage.dart';
import 'package:tapapp/domain/learning_progress/home_dashboard_provider.dart';
import 'package:tapapp/domain/learning_progress/resend_on_open.dart';
import 'package:tapapp/domain/me/level.dart';
import 'package:tapapp/domain/me/my_projects.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';
import 'package:tapapp/domain/program_content/program_content_provider.dart';
import 'package:tapapp/domain/me/me_provider.dart';
import 'package:tapapp/domain/profile/active_profile_model.dart';
import 'package:tapapp/domain/profile/profile_provider.dart';
import 'package:tapapp/features/me/presentation/me_screen.dart';

class _FakeRepo implements MagicLinkRepository {
  final switched = <String>[];

  @override
  Future<RedeemedStudent> switchStudent(String studentId) async {
    switched.add(studentId);
    return RedeemedStudent(studentId: studentId, name: studentId, grade: '5');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<_FakeRepo> _pumpMe(
  WidgetTester tester, {
  ClassroomProgressStage stage = ClassroomProgressStage.watchVideo,
  FeedbackStage? feedback,
  LevelProgress? level,
  List<MyProject> projects = const [],
}) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);

  final repo = _FakeRepo();
  final router = GoRouter(
    initialLocation: AppRoutes.me,
    routes: [
      GoRoute(path: AppRoutes.me, builder: (_, _) => const MeScreen()),
      GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('HOME PAGE')),
      GoRoute(
        path: AppRoutes.classroom,
        builder: (_, _) => const Text('ACTIVITY PAGE'),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        meDataProvider.overrideWith(
          (ref) async => MeData(
            studentName: 'Durva',
            grade: '5',
            school: null,
            subject: null,
            points: 10,
            level: level,
            projects: projects,
          ),
        ),
        activeProfileProvider.overrideWith(
          (ref) async => const ActiveProfileModel(
            phone: '',
            learnerId: 'S1',
            studentName: 'Durva',
          ),
        ),
        linkRosterProvider.overrideWith(
          (ref) async => const [
            RedeemedStudent(studentId: 'S1', name: 'Durva', grade: '5'),
            RedeemedStudent(studentId: 'S2', name: 'Manu', grade: '8'),
          ],
        ),
        learningDashboardProvider.overrideWith(
          (ref) async => LearningDashboard(
            progress: LearningProgress(
              studentName: 'Durva',
              points: 10,
              videoDone: stage != ClassroomProgressStage.watchVideo,
              submissionDone: false,
              quizDone: false,
              classroomStage: stage,
            ),
            unit: const CourseUnit(
              courseDisplay: 'Coding',
              unitName: 'Unit',
              thumbnailUrl: '',
            ),
            hasEnrollment: true,
            feedback: feedback,
          ),
        ),
        magicLinkRepositoryProvider.overrideWith((ref) async => repo),
        courseVerticalByIdProvider.overrideWith((ref) async => {}),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// After the student switches profile, the app goes to Home (the new student's
/// activity), and does not stay on Me.
void main() {
  testWidgets('switching profile goes to Home', (tester) async {
    final repo = await _pumpMe(tester);

    await tester.tap(find.text('Switch profile')); // the bar's button (Figma)
    await tester.pumpAndSettle();
    expect(find.text('Manu'), findsOneWidget);

    await tester.tap(find.text('Select')); // the other student's chip
    await tester.pumpAndSettle();
    expect(repo.switched, isEmpty); // only marked: Continue switches
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(repo.switched, ['S2']);
    expect(find.text('HOME PAGE'), findsOneWidget);
  });

  // Product team (16 Dec): "Send again" in the wrong-submission sheet goes to the
  // "Add your work" page (the activity), not to Home. The classroom reads a flag
  // to start that step at once.
  testWidgets('Send again in the sheet goes to the activity, not Home', (
    tester,
  ) async {
    await _pumpMe(
      tester,
      stage: ClassroomProgressStage.awaitingFeedback,
      feedback: FeedbackStage.notValid,
      projects: const [
        MyProject(
          unitName: 'Art from Waste',
          assignmentId: 'AS-1',
          stage: FeedbackStage.notValid,
        ),
      ],
    );
    await tester.tap(find.text('Art from Waste'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send again'));
    await tester.pumpAndSettle();

    expect(find.text('ACTIVITY PAGE'), findsOneWidget);
    expect(find.text('HOME PAGE'), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.text('ACTIVITY PAGE')),
    );
    expect(container.read(resendOnOpenProvider), isTrue);
  });

  // Figma M-ME-01: the Me page is white and the cards have an outline (product
  // bug #3). It was grey.
  testWidgets('the Me page is white, not grey', (tester) async {
    await _pumpMe(tester);
    // The Me page is the inner Scaffold; the outer one is the navigation shell.
    final scaffold = tester.widget<Scaffold>(
      find
          .descendant(
            of: find.byType(MeScreen),
            matching: find.byType(Scaffold),
          )
          .last,
    );
    expect(scaffold.backgroundColor, Colors.white);
  });

  // Product team (7 Dec, row 4): the card button follows the milestone, and it
  // opens the activity (where the next step is).
  group('the level card button', () {
    const level = LevelProgress(
      id: 'bronze',
      name: 'Bronze Buddy',
      nextName: 'Silver Buddy',
      label: '120 / 400',
      fraction: 0.3,
      points: 120,
      nextMin: 400,
    );
    final cases = {
      ClassroomProgressStage.watchVideo: 'Start Activity',
      ClassroomProgressStage.submitProject: 'Send your work',
      ClassroomProgressStage.takeQuiz: 'Start Quiz',
      ClassroomProgressStage.awaitingFeedback: 'Check Feedback',
    };
    for (final e in cases.entries) {
      testWidgets('${e.key.name}: ${e.value}', (tester) async {
        await _pumpMe(tester, stage: e.key, level: level);
        expect(find.text(e.value), findsOneWidget);
        await tester.tap(find.text(e.value));
        await tester.pumpAndSettle();
        expect(find.text('ACTIVITY PAGE'), findsOneWidget);
      });
    }

    // Project 1 has valid feedback that the student has not opened yet, so Home
    // is still on it ("Check Feedback"). The next project has no Start bubble: a
    // tap would only open the feedback (R-68; PM, journey.png and feedback.png).
    for (final f in [FeedbackStage.valid, FeedbackStage.notValid]) {
      testWidgets('$f feedback: the next project does not say it', (
        tester,
      ) async {
        await _pumpMe(
          tester,
          stage: ClassroomProgressStage.awaitingFeedback,
          feedback: f,
          level: level,
          projects: [
            MyProject(unitName: 'One', assignmentId: 'A1', stage: f),
            const MyProject(
              unitName: 'Two',
              assignmentId: 'A2',
              stage: FeedbackStage.notSent,
            ),
          ],
        );
        final card = f == FeedbackStage.valid
            ? 'Check Feedback'
            : 'Reshare Submission';
        expect(find.text(card), findsOneWidget, reason: 'the level card');
        // No Start bubble in either case: the feedback comes first (R-68).
        expect(find.text('Start Activity'), findsNothing, reason: 'bubble');
      });
    }

    testWidgets('work not valid: Reshare Submission', (tester) async {
      await _pumpMe(
        tester,
        stage: ClassroomProgressStage.awaitingFeedback,
        feedback: FeedbackStage.notValid,
        level: level,
      );
      expect(find.text('Reshare Submission'), findsOneWidget);
    });
  });
}
