import '../../../shared/text/first_name.dart';
import 'quiz_end_art.dart';
import 'video_reward.dart';
import '../../../l10n/gen/app_localizations.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/learner/learner_state_model.dart';
import '../../../domain/learner/learner_state_repository.dart';
import '../../../domain/learning_progress/picture_pieces.dart';
import '../../../domain/learning_progress/postponed_work.dart';
import '../../../domain/submission/feedback_state.dart';
import '../../../domain/submission/feedback_tracker.dart';
import '../../../domain/progress/progress_repository.dart';
import '../../../domain/progress/quiz_answers.dart';
import '../../../domain/progress/step_recorder.dart';
import '../../../domain/submission/submission_repository.dart';
import '../../../domain/submission/work_submitter.dart';
import '../../../core/network/api_exception.dart';
import '../models/activity_flow_model.dart';
import '../models/archetype_step_selector.dart';
import '../models/activity_step.dart';
import '../models/class_chat_message_model.dart';
import '../../../domain/learning_progress/classroom_progress_stage.dart';
import '../../../domain/learner/enrollment_model.dart';
import '../models/learner_archetype.dart';
import '../../../domain/program_content/course_detail_model.dart';
import '../models/submission_answer_model.dart';

/// `leave`: the student goes back to Home with the unit still open (R-66).
enum ClassSessionOutcome { none, choice, leave }

class ClassChatController extends ChangeNotifier {
  ClassChatController({
    required this.learnerId,
    required this.phone,
    required this.studentName,
    required this.courseDisplay,
    required this.l,
    required ActivityFlowModel flow,
    required CourseUnitModel unit,
    CourseUnitModel? nextUnit,
    required this.unitIndex,
    required LearnerStateModel initialLearnerState,
    required LearnerStateRepository learnerStateRepository,
    required StepRecorder stepRecorder,
    required WorkSubmitter workSubmitter,
    required FeedbackTracker feedbackTracker,
    FeedbackStage? initialFeedback,
    VoidCallback? onProgressSaved,
    this.rules = const PointRules(),
    this.startWithSendAgain = false,
    this.stepPause = const Duration(milliseconds: 800),
    this.typingPause = const Duration(seconds: 3),
  }) : _flow = flow,
       _unit = unit,
       _nextUnit = nextUnit,
       _learnerStateRepository = learnerStateRepository,
       _stepRecorder = stepRecorder,
       _workSubmitter = workSubmitter,
       _feedbackTracker = feedbackTracker,
       _feedback = initialFeedback,
       _learnerState = initialLearnerState,
       _startingPoints = initialLearnerState.xp ?? 0,
       _onProgressSaved = onProgressSaved {
    _begin();
  }

  /// The wait before the chat goes on by itself to the next step. Short: the
  /// student can scroll back to read.
  final Duration stepPause;

  /// How long the "writing" dots show at least (PM: 800 ms went by unseen).
  final Duration typingPause;

  final String learnerId;
  final String phone;
  final String studentName;

  /// The points the Worker gives for each step (`/app/config`).
  final PointRules rules;

  /// Opened from "Send again" in the project sheet (Me): a wrong submission goes
  /// straight to the "Add your work" step, not to the wrong-submission chat.
  final bool startWithSendAgain;
  bool _sentAgainOnOpen = false;
  final String courseDisplay;
  final int unitIndex;

  /// The student's language. Bot messages are built from it.
  final AppLocalizations l;

  String get unitName => _unit.name;
  bool get hasNextUnit => _nextUnit != null;
  String get nextUnitName => _nextUnit?.name ?? _unit.name;

  final ActivityFlowModel _flow;
  final CourseUnitModel _unit;
  final CourseUnitModel? _nextUnit;
  final LearnerStateRepository _learnerStateRepository;
  final StepRecorder _stepRecorder;
  final WorkSubmitter _workSubmitter;
  final FeedbackTracker _feedbackTracker;

  /// Where the work for this unit stands (R-83). Null: not known.
  FeedbackStage? _feedback;

  /// The newest submission and its feedback, when the Worker answered.
  SubmissionInfo? _latestSubmission;

  /// The student has seen the Results chat (or the unit was closed before).
  /// Valid feedback closes the unit only after this (R-68).
  late bool _resultsDone;

  /// "Send again" is running: the next send replaces a not-valid one (R-76).
  bool _resending = false;
  final VoidCallback? _onProgressSaved;

  LearnerStateModel _learnerState;
  LearnerStateModel get learnerState => _learnerState;
  final int _startingPoints;

  // v1 has one flow for every student (R-61). The old archetype is gone. This
  // fixed value keeps the Make step a photo or a video (R-63). The step
  // selector is rebuilt in M3 to M5.
  String get _currentArchetype => LearnerArchetype.submitter;

  final List<ClassChatMessage> _messages = [];
  List<ClassChatMessage> get messages => List.unmodifiable(_messages);

  bool get isAwaitingInput => _awaitingInput;
  bool _awaitingInput = false;

  bool get isAwaitingContinue => _awaitingContinue;
  bool _awaitingContinue = false;

  ClassSessionOutcome get outcome => _outcome;
  ClassSessionOutcome _outcome = ClassSessionOutcome.none;

  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  int _quizIndex = 0;
  int _quizCorrectCount = 0;

  /// The student's answers in question order, kept until the quiz is sent.
  final List<QuizAnswer> _quizAnswers = [];

  int _accumulatedVideoPoints = 0;
  bool _videoAlreadyRecorded = false;
  int _accumulatedSubmissionPoints = 0;
  int _accumulatedQuizPoints = 0;
  bool _videoWatchedThisUnit = false;
  bool _submissionAcceptedThisUnit = false;
  bool _videoProgressSaved = false;
  bool _submissionProgressSaved = false;
  bool _quizProgressSaved = false;

  /// How many times a step was finished in this visit (Watch, Make, Quiz, and the
  /// activity itself). The screen drops confetti for each one (product team,
  /// 8 Dec). Opening a finished activity does not count.
  int _celebrations = 0;
  int get celebrationCount => _celebrations;
  void _celebrate() {
    _celebrations++;
    notifyListeners();
  }

  bool _submissionRewardShown = false;

  SubmissionAnswer? _pendingWorkAnswer;

  /// The student chose "I'll do it later" on the Make step (R-66). Nothing is
  /// written to the server.
  bool _submissionPostponed = false;

  /// The student's total points from the last `submit_artwork` answer, saved
  /// when the step is saved on the phone.
  int? _pendingServerPoints;

  CourseAssignmentStepModel? _pendingAssignmentStep;
  CourseAssignmentModel? _pendingAssignment;

  final List<Timer> _pendingTimers = [];
  int _msgCounter = 0;

  CourseUnitModel get _currentUnit => _unit;
  CourseVideoModel? get _currentVideo {
    final vids = _currentUnit.videos;
    return vids.isNotEmpty ? vids.first : null;
  }

  CourseAssignmentModel? get _currentAssignment =>
      ArchetypeStepSelector.selectAssignment(
        _currentUnit.assignments,
        _currentArchetype,
      );

  List<CourseQuizQuestionModel> get _quizQuestions =>
      _currentUnit.quiz?.questions ?? const [];

  int get sessionTotalPoints =>
      _accumulatedVideoPoints +
      _accumulatedSubmissionPoints +
      _accumulatedQuizPoints;

  /// The points of THIS activity so far (shown in the header): 0 at the start,
  /// more with each step. Null when the server's rules are not known.
  // shortcut: the quiz points are the ones given in this visit. After the app is
  // reopened a finished quiz counts 0 here, because the Worker sends no points
  // for each unit. Use the real number when it does.
  int? activityPointsEarned(PointRules rules) => rules.earned(
    videoDone: _videoWatchedThisUnit && _videoProgressSaved,
    workSent: _submissionAcceptedThisUnit,
    feedbackValid: _feedback == FeedbackStage.valid,
    // While the quiz runs: +1 for each right answer at once (/app/config
    // quiz.points_per_correct_answer). Once saved, the Worker's number.
    quizPoints: _quizProgressSaved
        ? _accumulatedQuizPoints
        : _quizCorrectCount * rules.quizPerCorrect,
  );

  int get startingPoints => _startingPoints;

  int get displayedTotalPoints => startingPoints + sessionTotalPoints;

  ClassroomProgressStage get currentProgressStage {
    if (!_videoWatchedThisUnit) return ClassroomProgressStage.watchVideo;
    if (!_submissionAcceptedThisUnit) {
      return ClassroomProgressStage.submitProject;
    }
    if (!_quizProgressSaved) return ClassroomProgressStage.takeQuiz;
    if (_submissionNotRequired) return ClassroomProgressStage.unitCompleted;
    if (!(_feedback?.opensNextUnit ?? false)) {
      return ClassroomProgressStage.awaitingFeedback;
    }
    if (!_resultsDone) return ClassroomProgressStage.resultsReady;
    return ClassroomProgressStage.unitCompleted;
  }

  /// The unit can close only after valid feedback (R-83), unless it has no
  /// submission.
  bool get _feedbackAllowsCompletion =>
      _submissionNotRequired ||
      ((_feedback?.opensNextUnit ?? false) && _resultsDone);

  /// How many of the 4 pieces of today's picture are unlocked (R-69). It counts
  /// what the Worker has confirmed, and the 4th piece waits for valid feedback.
  int get unlockedPictureCount => unlockedPieces(
    videoDone: _videoWatchedThisUnit && _videoProgressSaved,
    workSent: _submissionAcceptedThisUnit,
    quizDone: _quizProgressSaved,
    feedbackValid: _feedback?.opensNextUnit ?? false,
  );

  double get revealProgress => pieceFraction(unlockedPictureCount);

  /// The review of the work has arrived (valid or not).
  bool get feedbackShown => _feedback != null;

  /// The step bar under the header (design M-C03): which steps are done and
  /// which one is the current one.
  ActivityStepBarState get stepBar => activityStepBar(
    videoDone: _videoWatchedThisUnit && _videoProgressSaved,
    workSent: _submissionAcceptedThisUnit,
    quizDone: _quizProgressSaved,
    resultsDone: _resultsDone || _pointsRevealed,
    makePostponed: _submissionPostponed,
    makeRequired: !_submissionNotRequired,
    rewardOpen: _videoRewardOpen,
  );

  bool _videoRewardOpen = false;

  /// "Yes Yes Yes" was tapped: the Results step is ticked (Figma C27) while the
  /// Continue is still to come. Only the step bar uses it; the unit closes in
  /// [_finishResults].
  bool _pointsRevealed = false;

  bool get _submissionNotRequired =>
      _currentAssignment == null || _currentAssignment!.steps.isEmpty;

  bool get _quizNotRequired => _quizQuestions.isEmpty;

  /// How many quiz questions this activity has.
  int get quizQuestionCount => _quizQuestions.length;

  bool get _hasCompletedRequiredStages =>
      _videoWatchedThisUnit &&
      _feedbackAllowsCompletion &&
      (_quizNotRequired || _quizProgressSaved);

  void _resumeCurrentStage() {
    switch (currentProgressStage) {
      case ClassroomProgressStage.watchVideo:
        _showVideoStartCheckpoint();
        return;
      case ClassroomProgressStage.submitProject:
        _runStep('AF-006');
        return;
      case ClassroomProgressStage.takeQuiz:
        _showQuizStartCheckpoint();
        return;
      case ClassroomProgressStage.awaitingFeedback:
        _showWaitingForFeedback();
        return;
      case ClassroomProgressStage.resultsReady:
        unawaited(_showResults());
        return;
      case ClassroomProgressStage.unitCompleted:
        return;
    }
  }

  void _begin() {
    final enrollment = _learnerState.enrollment;
    final progress = ClassroomProgressResolver.resolve(
      enrollment: enrollment ?? const EnrollmentModel(),
      unitIndex: unitIndex,
      unit: _currentUnit,
      feedback: _feedback,
    );
    _videoWatchedThisUnit = progress.videoDone;
    _resultsDone = (enrollment?.submissionIndex ?? 0) > unitIndex;
    _submissionAcceptedThisUnit = progress.workSent;
    _videoProgressSaved = _videoWatchedThisUnit;
    _submissionProgressSaved = _submissionAcceptedThisUnit;
    _quizProgressSaved = progress.quizDone;

    switch (progress.stage) {
      case ClassroomProgressStage.watchVideo:
        // Design M-C01: only TAP Buddy's start screen. The flow's greeting
        // bubbles (AF-001 to AF-003) are not shown.
        _showVideoStartCheckpoint();
        return;
      case ClassroomProgressStage.submitProject:
        _runStep('AF-006');
        return;
      case ClassroomProgressStage.takeQuiz:
        _showQuizStartCheckpoint();
        return;
      case ClassroomProgressStage.awaitingFeedback:
        _showWaitingForFeedback();
        return;
      case ClassroomProgressStage.resultsReady:
        unawaited(_showResults());
        return;
      case ClassroomProgressStage.unitCompleted:
        if (_learnerState.hasPendingLocalProgress) {
          unawaited(_completeUnitThenReveal());
          return;
        }
        _outcome = ClassSessionOutcome.choice;
        notifyListeners();
        return;
    }
  }

  String _interpolate(String template, {int? explicitPoints}) {
    final unit = _currentUnit;
    final hour = DateTime.now().hour;
    final partOfDay = hour < 12
        ? 'morning'
        : (hour < 17 ? 'afternoon' : 'evening');
    return template
        .replaceAll('{{name}}', studentName)
        .replaceAll('{{part_of_day}}', partOfDay)
        .replaceAll('{{unit_name}}', unit.name)
        .replaceAll('{{course_display}}', courseDisplay)
        .replaceAll(
          '{{video_description}}',
          _currentVideo?.description ?? unit.description,
        )
        .replaceAll(
          '{{video_points}}',
          '${explicitPoints ?? _currentVideo?.points ?? 0}',
        )
        .replaceAll('{{submission_points}}', '${explicitPoints ?? unit.xp}')
        .replaceAll('{{quiz_question_count}}', '${_quizQuestions.length}');
  }

  void _runStep(String stepId) {
    final step = _flow.step(stepId);
    if (step == null) {
      _completeUnitThenReveal();
      return;
    }

    switch (stepId) {
      case 'AF-004':
        _showVideoStartCheckpoint();
        return;
      case 'AF-006':
        // Figma M-S-07: TAP Buddy "writes" before the first bubble of the work
        // step (the pink line at the top).
        _scheduleAutoAdvance(
          stepPause.inMilliseconds,
          () => _emitStaticStep(step),
          typing: true,
        );
        return;
      case 'AF-007':
        _emitAssignmentStep(step);
        return;
      case 'AF-008':
        return;
      case 'AF-QUIZ-QUESTION':
        _emitQuizQuestionStep(step);
        return;
      case 'AF-011':
        _emitQuizSummaryStep();
        return;
    }

    if (step.isStatic) {
      _emitStaticStep(step);
    }
  }

  void _emitStaticStep(FlowStepModel step) {
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: step.stepId,
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.text,
        // The flow file has English only. The work step's text is an app text, so
        // it has Hindi (copy sheet M-S-01).
        text: step.stepId == 'AF-006'
            ? l.classMakeAndSend
            : _interpolate(step.displayText ?? ''),
      ),
    );
    _awaitingInput = false;
    notifyListeners();

    final next = step.nextStep;
    if (next == null) {
      _scheduleAutoAdvance(step.autoAdvanceMs ?? 1100, _completeUnitThenReveal);
      return;
    }

    // Between the bubble and the task card TAP Buddy "writes" (Figma M-S-07).
    final typing = next == 'AF-007';
    if (step.autoAdvanceMs != null) {
      _scheduleAutoAdvance(
        step.autoAdvanceMs!,
        () => _runStep(next),
        typing: typing,
      );
    } else {
      _scheduleAutoAdvance(1100, () => _runStep(next), typing: typing);
    }
  }

  void _emitVideoStep(FlowStepModel step) {
    final video = _currentVideo;
    if (video == null) {
      _runStep(step.nextStep ?? 'AF-006');
      return;
    }
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: step.stepId,
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.video,
        data: {
          'videoId': video.id,
          'title': video.name,
          'description': video.description,
          'youtubeId': video.youtubeId,
          'points': video.points,
        },
      ),
    );
    _awaitingInput = true;
    notifyListeners();
    // Issue 14: TAP Buddy writes (the dots, 3 s), then says to watch it all.
    if (!_videoWatchedThisUnit) {
      _scheduleAutoAdvance(0, () {
        if (!_videoWatchedThisUnit) _say(l.chatWatchFull);
      }, typing: true);
    }
  }

  Future<void> markVideoWatched() async {
    final msgIndex = _messages.lastIndexWhere(
      (m) => m.stepId == 'AF-004' && !m.isPending,
    );
    final video = _currentVideo;
    if (video == null || _videoWatchedThisUnit) return;

    _videoWatchedThisUnit = true;
    _awaitingInput = false;

    if (msgIndex != -1) {
      _messages[msgIndex] = _messages[msgIndex].copyWith(
        data: {..._messages[msgIndex].data, 'watched': true},
      );
    }

    final saved = await _saveVideoProgress();
    if (_disposed) return;
    if (!saved) {
      _videoWatchedThisUnit = false;
      _showProgressSaveRetry(l.chatSaveVideoFailed, action: 'save_video');
      return;
    }

    _awaitingInput = false;
    _showVideoReward();
  }

  /// The points picture after the video, with Continue (design M-C05). Continue
  /// shows the work step in the same thread.
  void _showVideoReward() {
    final reward = _videoReward();
    _pushCheckpoint(
      stepId: 'VIDEO-CHECKPOINT',
      image: reward.image,
      text: reward.text,
      buttonLabel: l.buttonContinue,
      action: 'video_reward',
    );
    _videoRewardOpen = true;
  }

  /// [boxOnly]: only the upload box and "I'll do it later", after work that was
  /// not valid (design C25 and M-C25). It goes away with the other status rows.
  void _emitAssignmentStep(FlowStepModel step, {bool boxOnly = false}) {
    final assignment = _currentAssignment;
    if (assignment == null || assignment.steps.isEmpty) {
      _submissionAcceptedThisUnit = true;
      _showQuizStartCheckpoint();
      return;
    }

    final assignStep = ArchetypeStepSelector.selectStep(
      assignment.steps,
      _currentArchetype,
    );
    if (assignStep == null) {
      _submissionAcceptedThisUnit = true;
      _showQuizStartCheckpoint();
      return;
    }
    _pendingAssignment = assignment;
    _pendingAssignmentStep = assignStep;

    final kind = SubmissionKindResolver.fromSubTypes(assignStep.subTypes);

    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: boxOnly ? 'NOT-VALID' : step.stepId,
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.submission,
        data: {
          'assignmentName': assignment.name,
          'assignmentDesc': assignment.description,
          'unguidedText': assignStep.unguidedText,
          'guidedText': assignStep.guidedText,
          'subTypes': assignStep.subTypes,
          'validCriteria': assignStep.validCriteria,
          'submissionKind': kind.name,
          'stepNumber': 1,
          'stepTotal': 1,
          if (boxOnly) ...{'boxOnly': true, 'status': true},
        },
      ),
    );
    _awaitingInput = true;
    notifyListeners();
  }

  String _finalSubmissionPraise(int points) {
    final template = _flow.step('AF-008')?.displayText;
    return template == null
        ? l.chatPraise(studentName, points)
        : _interpolate(template, explicitPoints: points);
  }

  Future<void> submitAssignmentAnswer(SubmissionAnswer answer) async {
    final step = _pendingAssignmentStep;
    final assignment = _pendingAssignment;
    if (step == null || assignment == null || !_awaitingInput) return;

    _awaitingInput = false;

    // A photo or a video goes to the Worker. The feedback comes later (D6).
    // Other answers are checked against the flow criteria.
    final isMediaSubmission =
        answer.kind == SubmissionKind.image ||
        answer.kind == SubmissionKind.video ||
        answer.kind == SubmissionKind.imageVideo;

    // Design M-S-04: a photo or video shows as its own bubble, with no text line.
    if (!isMediaSubmission) {
      _push(
        ClassChatMessage(
          id: _newId(),
          stepId: 'AF-007',
          sender: ClassChatSender.user,
          contentType: ClassChatContentType.submissionAnswerEcho,
          text: answer.displaySummary,
          data: {
            'kind': answer.kind.name,
            'text': answer.text,
            'emoji': answer.emoji,
          },
        ),
      );
    }
    if (isMediaSubmission) {
      _push(
        ClassChatMessage(
          id: _newId(),
          stepId: 'AF-007',
          sender: ClassChatSender.user,
          contentType: ClassChatContentType.submissionAnswerEcho,
          data: {
            'isPreview': true,
            'previewBytes': answer.bytes,
            'isVideo': answer.kind == SubmissionKind.video,
          },
        ),
      );
    }
    if (isMediaSubmission) {
      await _sendWork(answer, assignment);
      return;
    }
    final passed = answer.matchesCriteria(step.validCriteria);
    if (passed) {
      _feedback = FeedbackStage.valid;
      _resultsDone = true;
    }
    _pushSubmissionReview(
      passed ? _finalSubmissionPraise(0) : l.chatTryPractice,
      passed: passed,
    );
    await _finishAssignmentStep(accepted: passed);
  }

  /// "I'll do it later" (R-66): go on to the quiz. Nothing is sent to the server.
  void postponeSubmission() {
    if (_pendingAssignmentStep == null || !_awaitingInput) return;
    _awaitingInput = false;
    _pendingAssignment = null;
    _pendingAssignmentStep = null;
    // Rejected work sent later: back to Home, the quiz is already done.
    if (_resending) return _leaveForLater();
    _submissionPostponed = true;
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'AF-007',
        sender: ClassChatSender.user,
        contentType: ClassChatContentType.submissionAnswerEcho,
        text: l.chatLaterEcho,
      ),
    );
    switch (afterDoItLater(quizDone: _quizProgressSaved)) {
      case PostponeNext.quiz:
        _push(
          ClassChatMessage(
            id: _newId(),
            stepId: 'AF-007-LATER',
            sender: ClassChatSender.bot,
            contentType: ClassChatContentType.text,
            text: l.chatLaterReply(firstName(studentName)),
            data: const {'audio': 'chatLaterReply'},
          ),
        );
        _showQuizStartCheckpoint();
      case PostponeNext.leave:
        _leaveForLater();
    }
  }

  /// Asks the Worker where the work stands. Valid feedback also marks the
  /// submission step as done on the phone, so the unit can close.
  Future<void> _refreshFeedback() async {
    final assignmentId = _currentAssignment?.assignmentId ?? '';
    if (assignmentId.isEmpty) return;
    final check = await _feedbackTracker.check(learnerId, assignmentId);
    if (_disposed || check == null) return;
    _feedback = check.stage;
    _latestSubmission = check.submission ?? _latestSubmission;
  }

  /// A bubble from TAP Buddy. [warning] makes it pink (design M-C25).
  /// [audio] is the app text key of its clip (assets/audio/index.json), so the
  /// bubble can show the speaker icon.
  void _say(
    String text, {
    bool warning = false,
    bool status = false,
    String? audio,
    bool speak = false,
  }) => _push(
    ClassChatMessage(
      id: _newId(),
      stepId: 'SAY',
      sender: ClassChatSender.bot,
      contentType: ClassChatContentType.text,
      text: text,
      data: {
        if (warning) 'warning': true,
        if (status) 'status': true,
        'audio': ?audio,
        if (speak)
          'speak': true, // the Worker reads this text aloud (no bundled clip)
      },
    ),
  );

  /// The messages about where the work stands (waiting, slow, not valid) are
  /// replaced when the state changes. The rest of the thread stays: this is one
  /// conversation, not a new screen (product feedback 2026-12).
  void _dropStatus() => _messages.removeWhere((m) => m.data['status'] == true);

  /// "I'm looking at your work, please wait" (R-68), or "taking longer than
  /// expected" after 24 hours. The student can leave or wait: the
  /// app checks by itself every 30 seconds while this is open.
  void _showWaitingForFeedback() {
    final stage = _feedback ?? FeedbackStage.waiting;
    if (stage == FeedbackStage.notValid) {
      _feedbackPoll?.cancel();
      _showNotValid();
      return;
    }
    _dropStatus();
    // Design M-C29: TAP Buddy says it is still checking, then the way out. The
    // app checks by itself, so there is no "Check again" button (product #53).
    // TAP Buddy "writes" first, as after the quiz result (PM, feedback.png).
    _scheduleAutoAdvance(stepPause.inMilliseconds, () {
      _say(
        l.chatWaitingHi(firstName(studentName)),
        status: true,
        audio: 'chatWaitingHi',
      );
      _say(l.chatWaitingStill, status: true, audio: 'chatWaitingStill');
      _say(l.chatWaitingKeep, status: true, audio: 'chatWaitingKeep');
      _pushCheckpoint(
        stepId: 'WAITING',
        image: null,
        text: '',
        buttonLabel: l.chatBackHome,
        action: 'not_today',
        extra: {'bare': true, 'status': true},
      );
      _startFeedbackPolling();
    }, typing: true);
  }

  Timer? _feedbackPoll;

  void _startFeedbackPolling() {
    _feedbackPoll?.cancel();
    _feedbackPoll = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_recheckFeedback()),
    );
    _pendingTimers.add(_feedbackPoll!);
  }

  Future<void> _recheckFeedback() async {
    final before = _feedback;
    await _refreshFeedback();
    if (_disposed) return;
    if (_feedback?.opensNextUnit ?? false) {
      _feedbackPoll?.cancel();
      unawaited(_showResults());
    } else if (_feedback != before) {
      _showWaitingForFeedback();
    }
  }

  // ---- Results chat (R-68) ----

  /// The Worker's feedback text, or a plain default when it sent none.
  String _feedbackText({required String fallback}) {
    final text = _latestSubmission?.feedback?.trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  /// The feedback is valid: TAP Buddy shows the feedback, asks "Do you want to
  /// know your total points?", and the "Yes" tap shows the "YOU WON" card. The
  /// header points change only after that tap, so the reveal is not spoiled.
  Future<void> _showResults() async {
    if (_latestSubmission == null) await _refreshFeedback();
    if (_disposed) return;
    _dropStatus();
    final name = firstName(studentName);
    // Design M-C24 and M-C26: three bubbles, then "Yes Yes Yes".
    _say(l.chatResultsHi(name), audio: 'chatResultsHi');
    _say(_feedbackText(fallback: l.chatValidDefault));
    _say(l.chatResultsAsk(name), audio: 'chatResultsAsk');
    _pushCheckpoint(
      stepId: 'RESULTS-ASK',
      image: null,
      text: '',
      buttonLabel: l.chatYesYesYes,
      action: 'results_points',
    );
    _revealSheetDue = true;
    notifyListeners();
  }

  bool _revealSheetDue = false;

  /// True once after the results screen was shown: the screen then opens the
  /// full picture sheet (design M-C26b).
  bool takeRevealSheetDue() {
    final due = _revealSheetDue;
    _revealSheetDue = false;
    return due;
  }

  /// The "Yes" tap: take the student's points from the Worker, and show what
  /// the valid work earned (the rise since the last answer). The points are the
  /// Worker's, not worked out here (R-75).
  Future<void> _revealPoints() async {
    final before = _learnerState.xp ?? 0;
    await _learnerStateRepository.refreshPoints(learnerId);
    final fresh = await _learnerStateRepository.readCached(learnerId);
    if (_disposed) return;
    if (fresh != null) _learnerState = fresh;
    final total = _learnerState.xp ?? before;
    // The Worker's `points_awarded` for the work wins: Home may already have taken
    // the points, so the total may not rise here.
    final awarded = _learnerStateRepository.lastWorkPoints ?? 0;
    final earned = awarded > 0
        ? awarded
        : (total > before ? total - before : 0);
    _accumulatedSubmissionPoints += earned;

    _pointsRevealed = true;
    _messages.removeWhere((m) => m.stepId == 'RESULTS-ASK');
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'RESULTS-YES',
        sender: ClassChatSender.user,
        contentType: ClassChatContentType.text,
        text: l.chatYesYesYes,
      ),
    );
    _pushCheckpoint(
      stepId: 'RESULTS-WON',
      image: 'assets/class-screen/you-won.png',
      text: '',
      buttonLabel: l.buttonContinue,
      action: 'results_done',
      // Product team (16 Dec): the card shows all points so far, as on Profile.
      extra: {'points': total, 'pointsLabel': l.classActivityPoints},
    );
    _celebrate(); // the activity is done (it also notifies)
  }

  /// The Results chat is over: mark the submission step as done on the phone,
  /// and close the unit (R-83).
  Future<void> _finishResults() async {
    _resultsDone = true;
    _learnerState = await _learnerStateRepository.applyValidFeedback(
      learnerId,
      unitIndex: unitIndex,
    );
    if (_disposed) return;
    unawaited(_completeUnitThenReveal());
  }

  // ---- Not valid: send again (R-76) ----

  /// The work is not valid. The student is told why (the Worker's feedback) and
  /// can send again, as often as needed: there is no limit on attempts.
  void _showNotValid() {
    // From the project sheet the student already tapped "Send again": show the
    // work step, not the explanation again. Only the first time.
    if (startWithSendAgain && !_sentAgainOnOpen) {
      _sentAgainOnOpen = true;
      _sendAgain();
      return;
    }
    _dropStatus();
    // Design M-C25A: the "Wrong submission!" picture, the Worker's reason when
    // it sent one, TAP Buddy's message, then the upload box.
    final name = firstName(studentName);
    _pushCheckpoint(
      stepId: 'NOT-VALID-ART',
      image: 'assets/class-screen/wrong-submission.webp',
      text: '',
      buttonLabel: '',
      action: 'wrong_submission_art',
    );
    final reason = _latestSubmission?.feedback?.trim() ?? '';
    if (reason.isNotEmpty) _say(reason, warning: true, status: true);
    // The review-valid points, like the project page (product team, 8 Dec).
    _say(
      rules.reviewValid > 0
          ? l.chatWrongSubmission(name, rules.reviewValid)
          : l.chatWrongSubmissionNoPoints(name),
      warning: true,
      status: true,
      audio: rules.reviewValid > 0 ? null : 'chatWrongSubmissionNoPoints',
      speak: rules.reviewValid > 0,
    );
    final assignment = _currentAssignment;
    final step = _flow.step('AF-007');
    if (step == null || assignment == null || assignment.steps.isEmpty) return;
    _startResend(assignment.assignmentId);
    _emitAssignmentStep(step, boxOnly: true);
  }

  /// A new upload of rejected work, with a new slot and a new key.
  void _startResend(String assignmentId) {
    _workSubmitter.startNewAttempt(assignmentId);
    _resending = true;
  }

  /// "Send again" on the project sheet: the whole work step.
  void _sendAgain() {
    final assignmentId = _currentAssignment?.assignmentId ?? '';
    if (assignmentId.isEmpty) return;
    _startResend(assignmentId);
    _runStep('AF-006');
  }

  /// After the quiz: ask again if the student is ready to share the work. The
  /// bubble and the work step come in the same thread; its "I'll do it later"
  /// is the way out (Home).
  void _askToShareWork() {
    _say(l.chatReadyShare);
    _submissionPostponed = false;
    _runStep('AF-006');
  }

  /// "Not today": back to Home. The unit stays open and Home shows the
  /// "send project" card, because the video and the quiz are done and there is
  /// no submission yet.
  void _leaveForLater() {
    _outcome = ClassSessionOutcome.leave;
    _onProgressSaved?.call();
    notifyListeners();
  }

  void _pushSubmissionReview(String text, {required bool passed}) => _push(
    ClassChatMessage(
      id: _newId(),
      stepId: 'AF-008',
      sender: ClassChatSender.bot,
      contentType: ClassChatContentType.submissionReview,
      text: text,
      data: {'passed': passed, 'isFinalStep': passed},
    ),
  );

  /// Sends the photo or video to the Worker (slot, upload, `submit_artwork`).
  /// The points shown are the ones the Worker gives (+25 for attempt 1).
  Future<void> _sendWork(
    SubmissionAnswer answer,
    CourseAssignmentModel assignment,
  ) async {
    var points = 0;
    var alreadySent = false;
    _sentBefore = false;
    uploadProgress.value = 0;
    try {
      final bytes = answer.bytes;
      if (bytes == null || assignment.assignmentId.isEmpty) {
        throw StateError('No file or no assignment id to send.');
      }
      final result = await _workSubmitter.submit(
        assignmentId: assignment.assignmentId,
        type: answer.kind == SubmissionKind.video
            ? SubmissionType.video
            : SubmissionType.image,
        bytes: bytes,
        onProgress: (p) => uploadProgress.value = p,
      );
      points = result.pointsAwarded;
      _pendingServerPoints = result.pointsTotal;
      await _feedbackTracker.markSent(learnerId, assignment.assignmentId);
      _feedback = FeedbackStage.waiting;
    } on ApiException catch (e) {
      if (e.code != 'CONFLICT') return _workNotSent(answer);
      // There is no attempt limit any more (decided 2026-11-27). A CONFLICT now
      // means the Worker already has this send (same key or same photo): go on.
      // shortcut: ask the backend what CONFLICT means now, because the same
      // photo sent twice may need "choose another photo" instead.
      alreadySent = true;
      _feedback ??= FeedbackStage.waiting;
    } on FileTooBigException {
      _pushCheckpoint(
        stepId: 'SUBMISSION-RETRY',
        image: null,
        text: l.chatFileTooBig,
        buttonLabel: l.chatSubmitAgain,
        action: 'submission_retry',
        extra: {'audio': 'chatProTip'}, // the speaker icon (Figma C25)
      );
      return;
    } catch (e) {
      debugPrint('Could not send the work: $e');
      return _workNotSent(answer);
    }
    _pendingWorkAnswer = null;
    uploadProgress.value = null;
    if (_resending) {
      _resending = false;
      _showWaitingForFeedback();
      return;
    }
    // The Congratulations card and the "proud" bubble come after the progress is
    // saved (`_continueToQuizAfterSavedSubmission`).
    _sentBefore = alreadySent;
    await _finishAssignmentStep(accepted: true, points: points);
  }

  /// How much of the photo or video is uploaded, 0 to 1. Null when no upload
  /// runs. The preview bubble shows it as "Sending… 60%" (design M-S-04).
  final uploadProgress = ValueNotifier<double?>(null);

  /// A file is dragged over the page and the work card would take it (desktop,
  /// Figma S-02): the whole chat column is highlighted.
  final fileDragOver = ValueNotifier<bool>(false);

  /// The Worker said this work was sent before (a CONFLICT): no points card.
  bool _sentBefore = false;

  void _workNotSent(SubmissionAnswer answer) {
    _pendingWorkAnswer = answer;
    uploadProgress.value = null;
    _showProgressSaveRetry(l.chatSendWorkFailed, action: 'send_work');
  }

  void _retrySendWork() {
    final answer = _pendingWorkAnswer;
    final assignment = _pendingAssignment;
    if (answer == null || assignment == null) return;
    unawaited(_sendWork(answer, assignment));
  }

  Future<void> _finishAssignmentStep({
    required bool accepted,
    int points = 0,
  }) async {
    _pendingAssignment = null;
    _pendingAssignmentStep = null;
    if (accepted) {
      _submissionAcceptedThisUnit = true;
      _accumulatedSubmissionPoints += points;

      final saved = await _saveSubmissionProgress(points);
      if (_disposed) return;
      if (!saved) {
        _showProgressSaveRetry(
          l.chatSaveSubmissionFailed,
          action: 'save_submission',
        );
        return;
      }
      await _continueToQuizAfterSavedSubmission();
    } else {
      _pushCheckpoint(
        stepId: 'SUBMISSION-RETRY',
        image: null,
        text: l.chatProTip,
        buttonLabel: l.chatSubmitAgain,
        action: 'submission_retry',
      );
    }
  }

  void _emitQuizQuestionStep(FlowStepModel step) {
    if (_quizIndex >= _quizQuestions.length) {
      _runStep('AF-011');
      return;
    }
    final question = _quizQuestions[_quizIndex];
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: step.stepId,
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.quizQuestion,
        data: {
          'questionIndex': _quizIndex,
          'totalQuestions': _quizQuestions.length,
          'question': question.question,
          'options': question.options,
          'answerKey': question.answerKey,
        },
      ),
    );
    _awaitingInput = true;
    notifyListeners();
  }

  void submitQuizAnswer(String optionKey) {
    if (_quizIndex >= _quizQuestions.length || !_awaitingInput) return;
    final question = _quizQuestions[_quizIndex];
    _awaitingInput = false;

    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'AF-QUIZ-QUESTION',
        sender: ClassChatSender.user,
        contentType: ClassChatContentType.quizAnswerEcho,
        text: question.options[optionKey] ?? optionKey,
      ),
    );

    final isCorrect = optionKey == question.answerKey;
    // Right or wrong comes from the key on the phone, at once. The points come
    // later, from the Worker's answer to the whole quiz (R-41, R-91).
    _quizAnswers.add(quizAnswerFor(question, optionKey));
    if (isCorrect) _quizCorrectCount++;

    // The answer stays in the chat after every question (not a pop-up). No
    // points here: the Worker gives them at the end (R-41).
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'AF-QUIZ-FEEDBACK',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.quizFeedback,
        data: {
          'isCorrect': isCorrect,
          'correctOptionText': question.options[question.answerKey],
          'explanation': question.explanation,
        },
      ),
    );

    _quizIndex++;
    final hasMore = _quizIndex < _quizQuestions.length;
    // Same time for right and wrong: the student needs time to read the answer.
    const autoAdvanceMs = 2500;
    _scheduleAutoAdvance(autoAdvanceMs, () {
      if (hasMore) {
        _runStep('AF-QUIZ-QUESTION');
      } else {
        _runStep('AF-011');
      }
    });
  }

  /// The quiz is over. The summary is shown after the answers are saved
  /// (`_saveQuizThenShowEnd`).
  void _emitQuizSummaryStep() {
    _awaitingInput = false;
    unawaited(_saveQuizThenShowEnd());
  }

  /// Design M-C20: "Let's start the ... Quiz", then a "Quiz" button. The student
  /// taps it ([_startQuiz]) and the first question follows.
  void _showQuizStartCheckpoint() {
    // TAP Buddy "writes" first (Figma M-C19 and M-C20, PM quiz_start.png).
    _scheduleAutoAdvance(stepPause.inMilliseconds, () {
      _say(l.chatStartQuiz(_currentUnit.name), speak: true);
      _pushCheckpoint(
        stepId: 'QUIZ-START',
        image: null,
        text: '',
        buttonLabel: l.chatQuizButton,
        action: 'quiz_start',
      );
      _quizStartOpen = true;
    }, typing: true);
  }

  bool _quizStartOpen = false;

  /// The "Quiz" tap: the button becomes the student's reply, the "Let's begin"
  /// picture comes, then the first question (design M-C20).
  void _startQuiz() {
    if (!_quizStartOpen) return; // a second tap
    _quizStartOpen = false;
    _messages.removeWhere((m) => m.stepId == 'QUIZ-START');
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'QUIZ-START-ECHO',
        sender: ClassChatSender.user,
        contentType: ClassChatContentType.text,
        text: l.chatQuizButton,
      ),
    );
    _pushCheckpoint(
      stepId: 'QUIZ-START-ART',
      image: 'assets/class-screen/lets_begin.png',
      text: '',
      buttonLabel: '',
      action: 'quiz_begin_art',
    );
    _scheduleAutoAdvance(
      stepPause.inMilliseconds,
      () => _runStep('AF-QUIZ-QUESTION'),
    );
  }

  /// Design M-C01: the start page (activity name, TAP Buddy, Watch). It is its
  /// own page, with no step bar and no picture badge.
  void _showVideoStartCheckpoint() {
    _pushCheckpoint(
      stepId: 'VIDEO-START',
      image: null,
      text: l.chatTodayPlay(_currentUnit.name),
      buttonLabel: l.chatWatchButton,
      action: 'video',
    );
  }

  /// Watch was tapped: the start page (design M-C01) gives way to the video chat
  /// (design M-C03).
  void openVideo() {
    if (_messages.any((m) => m.stepId == 'AF-004')) return; // a second tap
    _messages.clear();
    final step = _flow.step('AF-004');
    if (step != null) _emitVideoStep(step);
    notifyListeners();
  }

  void _pushCheckpoint({
    required String stepId,
    required String? image,
    required String text,
    required String buttonLabel,
    required String action,
    String? secondaryLabel,
    String? secondaryAction,
    Map<String, dynamic>? extra,
  }) {
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: stepId,
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.checkpoint,
        text: text,
        data: {
          ...?extra,
          'image': ?image,
          'buttonLabel': buttonLabel,
          'action': action,
          'secondaryLabel': ?secondaryLabel,
          'secondaryAction': ?secondaryAction,
        },
      ),
    );
    _awaitingInput = false;
    notifyListeners();
  }

  /// The button of this checkpoint was used: it stays in the thread, disabled.
  void _markDone(String stepId) {
    final i = _messages.indexWhere((m) => m.stepId == stepId);
    if (i < 0) return;
    _messages[i] = _messages[i].copyWith(
      data: {..._messages[i].data, 'done': true},
    );
    notifyListeners();
  }

  /// The student tapped the video.
  bool get videoWatched => _videoWatchedThisUnit;

  void continueCheckpoint(String action) {
    switch (action) {
      case 'video':
        openVideo();
        return;
      case 'video_reward':
        if (!_videoRewardOpen) return; // a second tap
        _videoRewardOpen = false;
        _markDone('VIDEO-CHECKPOINT');
        _runStep('AF-006');
        return;
      case 'submission':
        _messages.clear();
        _runStep('AF-006');
        return;
      case 'not_today':
        _leaveForLater();
        return;
      case 'quiz_start':
        _startQuiz();
        return;
      case 'results_points':
        unawaited(_revealPoints());
        return;
      case 'results_done':
        unawaited(_finishResults());
        return;
      case 'submission_retry':
        _messages.clear();
        final step = _flow.step('AF-007');
        if (step != null) _emitAssignmentStep(step);
        return;
      case 'save_submission':
        _messages.removeWhere((m) => m.stepId == 'ERROR');
        unawaited(_retrySaveSubmissionThenShowQuiz());
        return;
      case 'send_work':
        _messages.removeWhere((m) => m.stepId == 'ERROR');
        _retrySendWork();
        return;
      case 'save_video':
        _messages.removeWhere((m) => m.stepId == 'ERROR');
        unawaited(_retrySaveVideoThenShowSubmission());
        return;
      case 'save_quiz':
        _messages.removeWhere((m) => m.stepId == 'ERROR');
        unawaited(_saveQuizThenShowEnd());
        return;
    }
  }

  Future<void> _saveQuizThenShowEnd() async {
    final saved = await _saveQuizProgress();
    if (_disposed) return;
    if (!saved) {
      _showProgressSaveRetry(l.chatSaveQuizFailed, action: 'save_quiz');
      return;
    }
    final total = _quizQuestions.length;
    final art = quizEndArt(correct: _quizCorrectCount, total: total);
    // Design M-C22 and the product team (8 Dec): two tiers in TAP Buddy's words.
    // More than 2 right: the picture and "You are very smart". 0 to 2 right: "You
    // gave your best", no picture. A quiz with no questions keeps the plain card.
    if (art != null) {
      _pushCheckpoint(
        stepId: 'QUIZ-COMPLETE-ART',
        image: art,
        text: '',
        buttonLabel: '',
        action: 'quiz_complete_art',
      );
      _say(
        l.chatQuizEnd(
          firstName(studentName),
          _quizCorrectCount,
          total,
          _accumulatedQuizPoints,
        ),
        speak: true,
      );
    } else if (total > 0) {
      _say(
        l.chatQuizEndLow(
          firstName(studentName),
          _quizCorrectCount,
          total,
          _accumulatedQuizPoints,
        ),
        speak: true,
      );
    } else {
      _push(
        ClassChatMessage(
          id: _newId(),
          stepId: 'AF-011',
          sender: ClassChatSender.bot,
          contentType: ClassChatContentType.quizSummary,
          text: _interpolate(
            _flow.step('AF-011')?.displayText ?? l.chatQuizComplete,
          ),
          data: {'correct': _quizCorrectCount, 'total': total},
        ),
      );
    }
    // What comes next depends on the work: send it, wait for the feedback, or
    // the results. `_completeUnitThenReveal` decides (design M-S-08, M-C29, M-C24).
    _scheduleAutoAdvance(
      stepPause.inMilliseconds,
      () => unawaited(_completeUnitThenReveal()),
    );
  }

  void _showProgressSaveRetry(String message, {required String action}) {
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'ERROR',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.errorRetry,
        text: message,
        data: {'action': action},
      ),
    );
    notifyListeners();
  }

  Future<void> _retrySaveSubmissionThenShowQuiz() async {
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'SAVING',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.loading,
      ),
    );
    notifyListeners();

    final saved = await _saveSubmissionProgress(_accumulatedSubmissionPoints);
    if (_disposed) return;
    _messages.removeWhere((m) => m.stepId == 'SAVING');

    if (!saved) {
      _showProgressSaveRetry(
        l.chatSaveSubmissionStill,
        action: 'save_submission',
      );
      return;
    }

    await _continueToQuizAfterSavedSubmission();
    notifyListeners();
  }

  Future<void> _continueToQuizAfterSavedSubmission() async {
    if (!_submissionRewardShown) {
      // The thread stays (design M-S-04): the prompt and the photo.
      // The upload card is done, so it goes.
      _messages.removeWhere(
        (m) => m.contentType == ClassChatContentType.submission,
      );
      // Design M-C19: "I made this" comes before the photo once the work is
      // sent (while it is being sent, only the photo shows, M-S-04).
      final photo = _messages.indexWhere((m) => m.data['isPreview'] == true);
      if (photo != -1) {
        _messages.insert(
          photo,
          ClassChatMessage(
            id: _newId(),
            stepId: 'AF-007',
            sender: ClassChatSender.user,
            contentType: ClassChatContentType.submissionAnswerEcho,
            text: l.chatIMadeThis,
          ),
        );
      }
      if (_accumulatedSubmissionPoints > 0) {
        _push(
          ClassChatMessage(
            id: _newId(),
            stepId: 'SUBMISSION-REWARD',
            sender: ClassChatSender.bot,
            contentType: ClassChatContentType.submissionReward,
            data: {
              'studentName': studentName,
              'points': _accumulatedSubmissionPoints,
            },
          ),
        );
      }
      // Design M-C19: TAP Buddy's words are a bubble under the card.
      _say(
        _sentBefore
            ? l.chatAlreadySent
            : l.chatSubmissionProud(firstName(studentName)),
        audio: _sentBefore ? null : 'chatSubmissionProud',
      );
      _scheduleAutoAdvance(
        stepPause.inMilliseconds,
        continueAfterSubmissionReward,
      );
      _submissionRewardShown = true;
      notifyListeners();
    }
  }

  void continueAfterSubmissionReward() {
    if (!_submissionRewardShown) return;
    // The quiz may be done already (the student postponed the work, R-66).
    if (_quizNotRequired || _quizProgressSaved) {
      unawaited(_completeUnitThenReveal());
      return;
    }
    _showQuizStartCheckpoint();
  }

  Future<void> _retrySaveVideoThenShowSubmission() async {
    final video = _currentVideo;
    if (video == null) return;

    final saved = await _saveVideoProgress();
    if (_disposed) return;
    if (!saved) {
      _showProgressSaveRetry(l.chatSaveVideoStill, action: 'save_video');
      return;
    }

    _showVideoReward();
  }

  VideoReward _videoReward() => videoReward(
    l,
    studentName: studentName,
    points: _accumulatedVideoPoints,
    alreadyRecorded: _videoAlreadyRecorded,
  );

  /// Records the video on the Worker, then on the phone. The points shown are
  /// the ones the Worker gave (R-41). On a failure it returns false and the
  /// student sees the Retry button. The retry sends the same key.
  Future<bool> _saveVideoProgress() async {
    if (_videoProgressSaved) return true;
    final video = _currentVideo;
    if (video == null) return true;
    _videoProgressSaved = true;
    var saved = false;
    try {
      final record = await _stepRecorder.recordVideo(
        unitId: _currentUnit.unitId,
        videoId: video.videoId,
      );
      _accumulatedVideoPoints = record.pointsAwarded;
      _videoAlreadyRecorded = record.alreadyRecorded;
      _learnerState = await _learnerStateRepository.applyLocalProgress(
        learnerId: learnerId,
        xp: record.pointsAwarded,
        videoIndex: unitIndex + 1,
      );
      final total = record.pointsTotal;
      if (total != null) {
        await _learnerStateRepository.applyServerPoints(learnerId, total);
      }
      saved = true;
    } catch (e) {
      debugPrint('Could not record the video: $e');
      saved = false;
    }
    _videoProgressSaved = saved;
    if (saved) {
      _onProgressSaved?.call();
      _celebrate();
    }
    return saved;
  }

  Future<bool> _saveSubmissionProgress(int points) async {
    if (_submissionProgressSaved) return true;
    final sentOnly = _feedback != FeedbackStage.valid;
    _submissionProgressSaved = true;
    var saved = false;
    try {
      _learnerState = await _learnerStateRepository.applyLocalProgress(
        learnerId: learnerId,
        xp: points,
        submissionIndex: unitIndex + 1,
        // The work is sent, but not done: only valid feedback finishes the
        // submission step (R-83).
        submissionSentOnly: sentOnly,
      );
      final total = _pendingServerPoints;
      if (total != null) {
        await _learnerStateRepository.applyServerPoints(learnerId, total);
      }
      saved = true;
    } catch (_) {
      saved = false;
    }
    _submissionProgressSaved = saved;
    if (saved) {
      _onProgressSaved?.call();
      _celebrate();
    }
    return saved;
  }

  /// Sends the quiz to the Worker once, then saves it on the phone. The points
  /// are the ones the Worker gave. On a failure it returns false and the
  /// student sees the Retry button. The retry sends the same key.
  Future<bool> _saveQuizProgress() async {
    if (_quizProgressSaved) return true;
    final quiz = _currentUnit.quiz;
    if (quiz == null) return true;
    _quizProgressSaved = true;
    var saved = false;
    try {
      final record = await _stepRecorder.recordQuiz(
        unitId: _currentUnit.unitId,
        quizId: quiz.quizId,
        answers: List.unmodifiable(_quizAnswers),
      );
      _accumulatedQuizPoints = record.pointsAwarded;
      _learnerState = await _learnerStateRepository.applyLocalProgress(
        learnerId: learnerId,
        xp: record.pointsAwarded,
        quizIndex: unitIndex + 1,
      );
      final total = record.pointsTotal;
      if (total != null) {
        await _learnerStateRepository.applyServerPoints(learnerId, total);
      }
      saved = true;
    } catch (e) {
      debugPrint('Could not record the quiz: $e');
      saved = false;
    }
    _quizProgressSaved = saved;
    if (saved) {
      _onProgressSaved?.call();
      _celebrate();
    }
    return saved;
  }

  void continueAfterReview() {
    if (!_awaitingContinue) return;
    _awaitingContinue = false;
    unawaited(_completeUnitThenReveal());
  }

  Future<void> _completeUnitThenReveal() async {
    if (_hasCompletedUnit) return;

    // The work is sent and the quiz is done: ask the Worker if the feedback is
    // valid yet (R-83).
    if (_videoWatchedThisUnit &&
        (_quizNotRequired || _quizProgressSaved) &&
        _submissionAcceptedThisUnit &&
        !_feedbackAllowsCompletion) {
      await _refreshFeedback();
      if (_disposed) return;
    }

    if (!_hasCompletedRequiredStages) {
      if (shouldAskToShareWork(
        postponed: _submissionPostponed,
        quizDone: _quizProgressSaved,
        workSent: _submissionAcceptedThisUnit,
      )) {
        _askToShareWork();
        return;
      }
      _resumeCurrentStage();
      notifyListeners();
      return;
    }

    _hasCompletedUnit = true;

    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: 'SAVING',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.loading,
      ),
    );
    notifyListeners();

    try {
      await _learnerStateRepository.markLocalProgressReady(learnerId);
      final submittedState = await _learnerStateRepository.completeUnitLocally(
        learnerId,
      );

      _learnerState = submittedState;

      _outcome = ClassSessionOutcome.choice;
      _onProgressSaved?.call();
      notifyListeners();
    } catch (_) {
      _hasCompletedUnit = false;
      _messages.removeWhere((m) => m.stepId == 'SAVING');
      _errorMessage = l.chatSaveGeneric;
      _push(
        ClassChatMessage(
          id: _newId(),
          stepId: 'ERROR',
          sender: ClassChatSender.bot,
          contentType: ClassChatContentType.errorRetry,
          text: _errorMessage,
        ),
      );
      notifyListeners();
    }
  }

  bool _hasCompletedUnit = false;

  void retryAfterError() {
    final error = _messages.lastWhere(
      (m) => m.stepId == 'ERROR',
      orElse: () => ClassChatMessage(
        id: _newId(),
        stepId: 'ERROR',
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.errorRetry,
      ),
    );
    final action = error.data['action'] as String?;
    _messages.removeWhere((m) => m.stepId == 'ERROR');
    _errorMessage = null;
    switch (action) {
      case 'save_video':
        unawaited(_retrySaveVideoThenShowSubmission());
        return;
      case 'save_submission':
        unawaited(_retrySaveSubmissionThenShowQuiz());
        return;
      case 'send_work':
        _retrySendWork();
        return;
      case 'save_quiz':
        unawaited(_saveQuizThenShowEnd());
        return;
    }
    unawaited(_completeUnitThenReveal());
  }

  /// Runs [callback] after [ms]. With [typing], the chat shows TAP Buddy
  /// "writing" while it waits, and takes it away just before the next message.
  void _scheduleAutoAdvance(
    int ms,
    VoidCallback callback, {
    bool typing = false,
  }) {
    if (typing) _showTyping();
    final wait = typing && ms < typingPause.inMilliseconds
        ? typingPause.inMilliseconds
        : ms;
    final timer = Timer(Duration(milliseconds: wait), () {
      if (_disposed) return;
      if (typing) _hideTyping();
      callback();
    });
    _pendingTimers.add(timer);
  }

  static const _typingStepId = 'TYPING';

  void _showTyping() {
    _messages.removeWhere((m) => m.stepId == _typingStepId);
    _push(
      ClassChatMessage(
        id: _newId(),
        stepId: _typingStepId,
        sender: ClassChatSender.bot,
        contentType: ClassChatContentType.loading,
      ),
    );
  }

  void _hideTyping() {
    _messages.removeWhere((m) => m.stepId == _typingStepId);
    notifyListeners();
  }

  void _push(ClassChatMessage message) {
    _messages.add(message);
    notifyListeners();
  }

  String _newId() {
    _msgCounter++;
    return 'msg_$_msgCounter';
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _pendingTimers) {
      timer.cancel();
    }
    _pendingTimers.clear();
    uploadProgress.dispose();
    fileDragOver.dispose();
    super.dispose();
  }
}
