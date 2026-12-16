import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:tapapp/core/cache/local_cache.dart';
import 'package:tapapp/core/cache/secure_token_store.dart';
import 'package:tapapp/core/network/http_client.dart';
import 'package:tapapp/domain/learner/enrollment_model.dart';
import 'package:tapapp/domain/learner/learner_state_repository.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';
import 'package:tapapp/domain/program_content/course_detail_model.dart';
import 'package:tapapp/domain/progress/progress_repository.dart';
import 'package:tapapp/domain/progress/step_recorder.dart';
import 'package:tapapp/domain/submission/feedback_tracker.dart';
import 'package:tapapp/domain/submission/submission_repository.dart';
import 'package:tapapp/domain/submission/work_submitter.dart';
import 'package:tapapp/features/classroom/models/activity_flow_model.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/providers/class_chat_controller.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import '../../../support/fake_worker.dart';

/// A recorder that works, or fails on demand (to test the retry bubble).
class FakeRecorder implements StepRecorder {
  bool failVideo = false;
  bool failQuiz = false;
  final calls = <String>[];

  @override
  Future<StepRecord> recordVideo({
    required String unitId,
    required String videoId,
  }) async {
    calls.add('video');
    if (failVideo) throw Exception('offline');
    return const StepRecord(
      pointsAwarded: 10,
      pointsTotal: 10,
      alreadyRecorded: false,
    );
  }

  @override
  Future<StepRecord> recordQuiz({
    required String unitId,
    required String quizId,
    required List<QuizAnswer> answers,
  }) async {
    calls.add('quiz');
    if (failQuiz) throw Exception('offline');
    return const StepRecord(
      pointsAwarded: 20,
      pointsTotal: 40,
      alreadyRecorded: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSubmitter implements WorkSubmitter {
  @override
  void startNewAttempt(String assignmentId) {}

  @override
  Future<ArtworkResult> submit({
    required String assignmentId,
    required SubmissionType type,
    required Uint8List bytes,
    void Function(double)? onProgress,
  }) async => const ArtworkResult(
    submissionId: 'SUB-1',
    status: 'Pending',
    attemptNumber: 1,
    attemptsRemaining: 999,
    pointsAwarded: 25,
    pointsTotal: 65,
    isRepeat: false,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeTracker implements FeedbackTracker {
  @override
  Future<FeedbackCheck?> check(
    String learnerId,
    String assignmentId, {
    DateTime? now,
  }) async => null;

  @override
  Future<void> markSent(
    String learnerId,
    String assignmentId, {
    DateTime? now,
  }) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CourseUnitModel testUnit({int questions = 2}) => CourseUnitModel(
  unitId: 'U-1',
  name: 'Unit 1',
  description: 'About unit 1',
  requiredComponents: '',
  difficulty: '',
  xp: 50,
  videos: const [
    CourseVideoModel(
      id: 1,
      videoId: 'V-1',
      name: 'Video',
      description: 'A video',
      youtubeId: 'abc',
      points: 10,
    ),
  ],
  quiz: CourseQuizModel(
    id: 1,
    quizId: 'Q-1',
    name: 'Quiz',
    questions: [
      for (var i = 0; i < questions; i++)
        const CourseQuizQuestionModel(
          question: 'Which?',
          options: {'1': 'one', '2': 'two'},
          answerKey: '1',
          questionId: 'q',
        ),
    ],
  ),
  assignments: const [
    CourseAssignmentModel(
      id: 'a',
      sequence: 1,
      name: 'Make it',
      description: 'Make something',
      type: '',
      difficulty: '',
      assignmentId: 'AS-1',
      steps: [
        CourseAssignmentStepModel(
          step: 1,
          label: 'Photo',
          subTypes: 'image',
          unguidedText: 'Send a photo',
        ),
      ],
    ),
  ],
);

/// Builds a controller on the fakes. Call [close] in a tearDown.
class ChatHarness {
  late final Directory _dir;
  late final Box<String> _values;
  late final Box<String> _indexes;
  late final ClassChatController controller;
  final recorder = FakeRecorder();

  /// [notValid]: the student comes back after a work that was not valid (video
  /// and quiz done, work sent).
  static Future<ChatHarness> start({
    int questions = 2,
    bool notValid = false,

    /// The student comes back after the work was sent: it waits for feedback.
    bool waiting = false,
    PointRules rules = const PointRules(),

    /// "Send again" came from the project sheet on Me (product team, 16 Dec).
    bool startWithSendAgain = false,
  }) async {
    final h = ChatHarness();
    FlutterSecureStorage.setMockInitialValues({});
    h._dir = await Directory.systemTemp.createTemp('tap_chat_');
    Hive.init(h._dir.path);
    h._values = await Hive.openBox<String>('values');
    h._indexes = await Hive.openBox<String>('indexes');
    final cache = LocalCache.forTesting(h._values, h._indexes);
    final http = HttpClient(
      SecureTokenStore(const FlutterSecureStorage()),
      dio: Dio()
        ..httpClientAdapter = FakeWorkerAdapter(
          (r) => ok({'changed': false, 'updated_at': 1}),
        ),
    );
    final learner = LearnerStateRepository(
      http,
      cache,
      progress: ProgressRepository(http),
      resolveCourse: (id) async => 'Course-A',
    );
    final flow = ActivityFlowModel.fromJson(
      jsonDecode(
            File(
              'assets/flows/en/activity/activity_flow.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    );
    final state = await learner.fetchState(learnerId: 'S1');
    if (notValid || waiting) {
      state.enrollment = const EnrollmentModel(
        videosCompleted: 1,
        quizzesCompleted: 1,
      );
    }
    h.controller = ClassChatController(
      learnerId: 'S1',
      phone: '',
      studentName: 'Asha Kumar',
      courseDisplay: 'Course',
      l: lookupAppLocalizations(const Locale('en')),
      flow: flow,
      unit: testUnit(questions: questions),
      unitIndex: 0,
      initialLearnerState: state,
      learnerStateRepository: learner,
      stepRecorder: h.recorder,
      workSubmitter: FakeSubmitter(),
      feedbackTracker: FakeTracker(),
      initialFeedback: notValid
          ? FeedbackStage.notValid
          : waiting
          ? FeedbackStage.waiting
          : null,
      rules: rules,
      startWithSendAgain: startWithSendAgain,
      stepPause: const Duration(milliseconds: 50),
      typingPause: const Duration(milliseconds: 50),
    );
    return h;
  }

  List<ClassChatMessage> get thread => controller.messages;
  bool has(String stepId) => thread.any((m) => m.stepId == stepId);

  /// The student taps the "Quiz" button that starts the quiz (design M-C20).
  Future<void> startQuiz() async {
    await until(() => has('QUIZ-START'));
    controller.continueCheckpoint('quiz_start');
  }

  /// Waits (real time) until [test] is true. Auto-advance uses real timers.
  Future<void> until(bool Function() test, {int ms = 8000}) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (!test()) {
      if (DateTime.now().isAfter(end)) {
        throw StateError(
          'Waited too long. Thread: '
          '${thread.map((m) => m.stepId).join(', ')}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> close() async {
    controller.dispose();
    await _values.close();
    await _indexes.close();
    await _dir.delete(recursive: true);
  }
}
