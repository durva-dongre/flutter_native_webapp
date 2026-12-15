import '../../core/cache/cache_keys.dart';
import '../../core/cache/local_cache.dart';
import '../../core/network/http_client.dart';
import '../auth/redeemed_student.dart';
import '../profile/learner_profile_fields_model.dart';
import '../progress/progress_repository.dart';
import '../program_content/bundled_course.dart';
import '../program_content/course_detail_model.dart';
import 'enrollment_model.dart';
import 'learner_state_model.dart';

/// Picks the bundled course for a student from the Worker's `course_id`. It
/// throws `CourseNotBundledException` when that course is not in the app.
typedef CourseResolver = Future<String?> Function(String? serverCourseId);

/// The learner state in v1.
///
/// It is built from the login answer (name, points, course). The unit and the
/// step the student is on are kept on the phone, because the app follows the
/// bundled course order. The Worker owns the points: they come from its answers.
class LearnerStateRepository {
  LearnerStateRepository(
    this._http,
    this._localCache, {
    ProgressRepository? progress,
    CourseResolver? resolveCourse,
  }) : _progress = progress,
       _resolveCourse = resolveCourse;

  // ignore: unused_field
  final HttpClient _http;
  final LocalCache _localCache;
  final ProgressRepository? _progress;
  final CourseResolver? _resolveCourse;

  Future<LearnerStateModel?> readCached(String learnerId) async {
    final raw = _localCache.getForeverRaw(CacheKeys.learnerState(learnerId));
    if (raw == null) return null;
    return LearnerStateModel.fromCache(raw);
  }

  /// The saved state, or a new one built from the login answer. With
  /// [forceRefresh] the points are asked from the Worker (`sync`) and the unit
  /// step on the phone is kept. The Worker decides the course: if its
  /// `course_id` changed, the student starts the new course.
  Future<LearnerStateModel> fetchState({
    required String learnerId,
    bool forceRefresh = false,
  }) async {
    final cached = await readCached(learnerId);
    if (cached == null) return restoreLocalProgress(await _seed(learnerId));
    final moved = await followWorkerCourse(learnerId);
    if (moved != null) return restoreLocalProgress(moved);
    if (forceRefresh) await refreshPoints(learnerId);
    return restoreLocalProgress(await readCached(learnerId) ?? cached);
  }

  /// If the Worker's course for this student is not the saved one, starts the
  /// new course (unit 1, no saved steps) and returns the new state. Returns null
  /// when nothing changed. A course that is not bundled throws
  /// [CourseNotBundledException] and leaves the old progress untouched.
  Future<LearnerStateModel?> followWorkerCourse(String learnerId) async {
    final resolve = _resolveCourse;
    if (resolve == null) return null;
    final roster = _localCache.getForeverList(
      CacheKeys.linkRoster(),
      RedeemedStudent.fromJson,
    );
    final student = roster?.where((s) => s.studentId == learnerId).firstOrNull;
    if (student == null) return null;

    final course = await resolve(student.courseId); // throws if not bundled
    final cached = await readCached(learnerId);
    if (cached?.enrollment?.course == course) return null;

    await _localCache.delete(CacheKeys.activityProgress(learnerId));
    return _seed(learnerId);
  }

  Future<LearnerStateModel> _seed(String learnerId) async {
    final roster = _localCache.getForeverList(
      CacheKeys.linkRoster(),
      RedeemedStudent.fromJson,
    );
    final student = roster?.where((s) => s.studentId == learnerId).firstOrNull;
    final course = await _resolveCourse?.call(student?.courseId);
    final model = LearnerStateModel(
      learnerId: learnerId,
      profile: LearnerProfileFieldsModel(
        studentName: student?.name,
        language: student?.language,
      ),
      xp: student?.points ?? 0,
      enrollment: EnrollmentModel(course: course ?? student?.courseId),
    );
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(learnerId),
      model.toJson(),
    );
    return model;
  }

  /// Keeps the saved name and language the Worker just accepted. Home, Me and
  /// the chat read the name from here.
  Future<void> applyProfile(StudentProfile p) async {
    final state = await readCached(p.studentId);
    if (state == null) return;
    final old = state.profile;
    state.profile = LearnerProfileFieldsModel(
      studentName: p.name,
      language: p.language ?? old?.language,
      district: old?.district,
      state: old?.state,
      schoolId: old?.schoolId,
      schoolName: old?.schoolName,
      birthdate: old?.birthdate,
    );
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(p.studentId),
      state.toJson(),
    );
  }

  /// Takes the student's points from the Worker. A network problem keeps the
  /// saved points: the home screen must still open.
  Future<void> refreshPoints(String learnerId) async {
    final progress = _progress;
    if (progress == null) return;
    // An old answer must never be used after a failed sync.
    _workerUnitId = null;
    _workerActivityKnown = false;
    _workerCompleted = null;
    _workerLastSubmission = null;
    lastWorkPoints = null;
    try {
      final sync = await progress.sync(lastUpdated: 0);
      _workerLastSubmission = sync.changed ? sync.lastSubmission : null;
      lastWorkPoints = _workerLastSubmission?.pointsAwarded;
      _workerUnitId = sync.currentLearningUnit;
      // `changed: false` carries no data: nothing is known then.
      _workerActivityKnown = sync.changed;
      _workerActivity = sync.lastActivityType;
      _workerCompleted = sync.changed ? sync.completedActivities : null;
      final points = sync.points;
      if (!sync.changed && sync.updatedAt == 0) {
        // Nothing was ever recorded for this student (a reset account): what the
        // phone saved cannot be true. A real student has an `updated_at` above 0.
        await _forgetSavedData(learnerId);
        await applyServerPoints(learnerId, 0);
      } else if (points != null) {
        await _forgetIfAccountWasReset(learnerId, points);
        await applyServerPoints(learnerId, points);
      }
    } catch (_) {
      // Keep what we have.
    }
  }

  /// The Worker's points only go up (R-75). A total lower than the saved one
  /// means the account was reset on the server (a tester, or the product team).
  /// Then the phone forgets what it saved for this student. Only a real answer with
  /// points gets here: an error or a timeout never wipes anything.
  Future<void> _forgetIfAccountWasReset(
    String learnerId,
    int workerPoints,
  ) async {
    final saved = (await readCached(learnerId))?.xp ?? 0;
    if (workerPoints < saved) await _forgetSavedData(learnerId);
  }

  /// Forgets everything saved for one student (the course, the steps, the
  /// feedback states, the achievements, the Home celebration) and starts again
  /// from the login data. Other students on the phone are not touched.
  Future<void> _forgetSavedData(String learnerId) async {
    await _localCache.invalidateLearner(learnerId);
    await _localCache.deletePrefix(CacheKeys.feedbackPrefix(learnerId));
    await _localCache.delete(CacheKeys.homeCelebration(learnerId));
    await _seed(learnerId);
  }

  /// The points the newest work earned, from the latest `sync` (null if unknown).
  /// The Results chat shows it as "Activity Points".
  int? lastWorkPoints;

  /// The unit the Worker named in the latest successful `sync`. It is used once,
  /// by [alignToWorkerUnit].
  String? _workerUnitId;

  /// What the Worker said about the student's work in that unit
  /// (`last_activity_type`), when the same sync carried data.
  String? _workerActivity;
  bool _workerActivityKnown = false;

  /// The steps done in this unit, from the same sync (`completed_activities`).
  /// Null when the Worker did not send the list.
  Set<String>? _workerCompleted;

  /// The newest work, from the same sync. Used to keep the student on a unit
  /// whose work is not valid, even when the Worker already names the next unit.
  SubmissionInfo? _workerLastSubmission;

  /// Puts the student on the unit the Worker says (`current_learning_unit`): the
  /// Worker rejects progress for a unit that is not next in sequence. Does
  /// nothing when there is no fresh answer (the sync failed, or the Worker named
  /// no unit). Throws [UnitNotBundledException] when the id is not in [units]:
  /// the app never guesses another unit.
  Future<LearnerStateModel> alignToWorkerUnit(
    String learnerId,
    List<CourseUnitModel> units,
  ) async {
    final state =
        await readCached(learnerId) ?? LearnerStateModel(learnerId: learnerId);
    final id = _workerUnitId;
    final activity = _workerActivity;
    final activityKnown = _workerActivityKnown;
    var completed = _workerCompleted;
    final last = _workerLastSubmission;
    _workerLastSubmission = null;
    _workerUnitId = null;
    _workerActivity = null;
    _workerActivityKnown = false;
    _workerCompleted = null;
    final enrollment = state.enrollment;
    if (id == null || id.isEmpty || enrollment == null) {
      return restoreLocalProgress(state);
    }
    var index = units.indexWhere((u) => u.unitId == id);
    if (index < 0) throw UnitNotBundledException(id);

    // The next unit opens only after VALID feedback (R-83), but the Worker names
    // the next unit as soon as the work is graded, even a flagged one. Stay on
    // the unit of that work: its video and quiz are done, the work is not.
    // A valid work stays too until the student has seen its feedback: the phone
    // marks that (`submissionIndex` above the unit) when the Results chat ends.
    final lastUnit = last == null || !last.isGraded
        ? -1
        : units.indexWhere(
            (u) =>
                u.assignments.any((a) => a.assignmentId == last.assignmentId),
          );
    final unseen =
        lastUnit >= 0 &&
        (!last!.isValid || enrollment.submissionIndex <= lastUnit);
    if (unseen && lastUnit < index) {
      index = lastUnit;
      completed = const {'video', 'quiz', 'submission'};
    }

    // The student has just finished this unit: the feedback was valid and seen,
    // so the phone closed it. The Worker can be a moment behind and still name
    // this unit, with all three steps done. That is not a reset (a reset has
    // steps missing), so the phone keeps its place: going back showed the old
    // feedback again after "Let's go".
    if (completed != null &&
        completed.containsAll(const {'video', 'quiz', 'submission'}) &&
        enrollment.submissionIndex > index) {
      return restoreLocalProgress(state);
    }

    // Only the steps the Worker has recorded count. A work in `last_submission`
    // does not prove the video: after a reset the Worker can hold a work but no
    // watched video, and it refuses the quiz until the video is recorded.
    final aligned = enrollment.alignedToUnit(
      index,
      known: activityKnown,
      lastActivity: activity,
      completed: completed,
    );
    final saved = _localCache.getForeverRaw(
      CacheKeys.activityProgress(learnerId),
    );
    // Steps saved for another unit do not belong to this one. Steps for this
    // unit stay, unless the Worker says they did not happen (after a reset).
    if (saved != null &&
        (_localUnitIndex(saved) != index ||
            (activityKnown && _contradicts(saved, activity, completed)))) {
      await _localCache.delete(CacheKeys.activityProgress(learnerId));
    }
    state.enrollment = aligned;
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(learnerId),
      state.toJson(),
    );
    return restoreLocalProgress(state);
  }

  /// Saves the total the Worker gave in an answer.
  Future<void> applyServerPoints(String learnerId, int pointsTotal) async {
    final existing = await readCached(learnerId);
    if (existing == null) return;
    existing.xp = pointsTotal;
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(learnerId),
      existing.toJson(),
    );
  }

  /// The feedback is valid (R-83): the submission step is done, and so is the
  /// unit when the video and the quiz are done too.
  Future<LearnerStateModel> applyValidFeedback(
    String learnerId, {
    required int unitIndex,
  }) async {
    await applyLocalProgress(
      learnerId: learnerId,
      submissionIndex: unitIndex + 1,
    );
    return completeUnitLocally(learnerId);
  }

  /// Finishes the unit on the phone. The steps were already recorded on the
  /// Worker one by one, so there is nothing to send here.
  Future<LearnerStateModel> completeUnitLocally(String learnerId) async {
    final model =
        await readCached(learnerId) ?? LearnerStateModel(learnerId: learnerId);
    await _localCache.delete(CacheKeys.activityProgress(learnerId));
    model.hasPendingLocalProgress = false;
    model.pendingProgressXp = 0;
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(learnerId),
      model.toJson(),
    );
    return model;
  }

  Future<LearnerStateModel> applyLocalProgress({
    required String learnerId,
    int xp = 0,
    int? videoIndex,
    int? quizIndex,
    int? submissionIndex,

    /// The work was sent, but its feedback is not valid yet (R-83): keep the
    /// points, and do NOT mark the submission step as done. Only valid feedback
    /// does that (see [applyValidFeedback]).
    bool submissionSentOnly = false,
  }) async {
    final cachedState = await readCached(learnerId);
    final existing = _localCache.getForeverRaw(
      CacheKeys.activityProgress(learnerId),
    );
    final requestedIndex = videoIndex ?? submissionIndex ?? quizIndex;
    if (requestedIndex == null || requestedIndex <= 0) {
      throw ArgumentError('A positive unit progress index is required.');
    }
    final unitIndex = requestedIndex - 1;
    final sameUnit = existing != null && _localUnitIndex(existing) == unitIndex;
    final progress = <String, dynamic>{
      if (sameUnit) ...existing,
      'learner_id': learnerId,
      'course': cachedState?.enrollment?.course,
      'unit_index': unitIndex,
      'video_done': sameUnit
          ? (existing['video_done'] == true ||
                ((existing['video_index'] as num?)?.toInt() ?? 0) > unitIndex)
          : false,
      'submission_done': sameUnit
          ? (existing['submission_done'] == true ||
                ((existing['submission_index'] as num?)?.toInt() ?? 0) >
                    unitIndex)
          : false,
      'quiz_done': sameUnit
          ? (existing['quiz_done'] == true ||
                ((existing['quiz_index'] as num?)?.toInt() ?? 0) > unitIndex)
          : false,
      'ready_to_sync': false,
    };
    if (videoIndex != null) {
      progress['video_done'] = true;
      progress['video_xp'] = xp;
    }
    if (submissionIndex != null) {
      if (!submissionSentOnly) progress['submission_done'] = true;
      progress['submission_xp'] = xp;
    }
    if (quizIndex != null) {
      progress['quiz_done'] = true;
      progress['quiz_xp'] = xp;
    }
    progress['pending_xp'] =
        ((progress['video_xp'] as num?)?.toInt() ?? 0) +
        ((progress['submission_xp'] as num?)?.toInt() ?? 0) +
        ((progress['quiz_xp'] as num?)?.toInt() ?? 0);
    await _localCache.setForeverRaw(
      CacheKeys.activityProgress(learnerId),
      progress,
    );

    return restoreLocalProgress(
      cachedState ?? LearnerStateModel(learnerId: learnerId),
    );
  }

  Future<LearnerStateModel> restoreLocalProgress(
    LearnerStateModel serverState,
  ) async {
    final progress = _localCache.getForeverRaw(
      CacheKeys.activityProgress(serverState.learnerId),
    );
    if (progress == null) return serverState;

    final pendingCourse = progress['course'] as String?;
    if (pendingCourse != serverState.enrollment?.course) {
      await _localCache.delete(
        CacheKeys.activityProgress(serverState.learnerId),
      );
      return serverState;
    }

    final unitIndex = _localUnitIndex(progress);
    if (unitIndex == null) return serverState;
    final existingEnrollment = serverState.enrollment;
    if (existingEnrollment == null) return serverState;

    final videoDone =
        progress['video_done'] == true ||
        ((progress['video_index'] as num?)?.toInt() ?? 0) > unitIndex;
    final submissionDone =
        progress['submission_done'] == true ||
        ((progress['submission_index'] as num?)?.toInt() ?? 0) > unitIndex;
    final quizDone =
        progress['quiz_done'] == true ||
        ((progress['quiz_index'] as num?)?.toInt() ?? 0) > unitIndex;
    serverState.enrollment = existingEnrollment.copyWith(
      videosCompleted: _max(
        existingEnrollment.videosCompleted,
        unitIndex + (videoDone ? 1 : 0),
      ),
      submissionIndex: _max(
        existingEnrollment.submissionIndex,
        unitIndex + (submissionDone ? 1 : 0),
      ),
      quizzesCompleted: _max(
        existingEnrollment.quizzesCompleted,
        unitIndex + (quizDone ? 1 : 0),
      ),
    );
    final model = serverState;
    model.hasPendingLocalProgress = true;
    model.pendingProgressXp = (progress['pending_xp'] as num?)?.toInt() ?? 0;
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(serverState.learnerId),
      model.toJson(),
    );
    return model;
  }

  /// The saved steps say something the Worker's `last_activity_type` excludes.
  /// The video needs any activity, the quiz needs `quiz` (`submission` does not
  /// say), and the work is closed only by the Worker (R-83).
  ///
  /// With the Worker's list of completed steps, a saved video or quiz that is not
  /// in the list did not happen (for example after a reset).
  bool _contradicts(
    Map<String, dynamic> saved,
    String? activity,
    Set<String>? completed,
  ) {
    if (completed != null) {
      return (saved['video_done'] == true && !completed.contains('video')) ||
          (saved['quiz_done'] == true && !completed.contains('quiz')) ||
          saved['submission_done'] == true;
    }
    return _contradictsActivity(saved, activity);
  }

  bool _contradictsActivity(Map<String, dynamic> saved, String? activity) =>
      (saved['video_done'] == true && activity == null) ||
      (saved['quiz_done'] == true &&
          (activity == null || activity == 'video')) ||
      saved['submission_done'] == true;

  int? _localUnitIndex(Map<String, dynamic> progress) {
    final explicit = (progress['unit_index'] as num?)?.toInt();
    if (explicit != null) return explicit;
    final indexes = [
      (progress['video_index'] as num?)?.toInt(),
      (progress['submission_index'] as num?)?.toInt(),
      (progress['quiz_index'] as num?)?.toInt(),
    ].whereType<int>().where((value) => value > 0).toList();
    if (indexes.isEmpty) return null;
    return indexes.reduce((a, b) => a < b ? a : b) - 1;
  }

  int _max(int a, int b) => a > b ? a : b;

  Future<LearnerStateModel> prepareLocalUnit({
    required String learnerId,
    required int unitIndex,
  }) async {
    final state = await readCached(learnerId);
    final enrollment = state?.enrollment;
    final submissionIndex = enrollment?.submissionIndex ?? 0;
    await _localCache.setForeverRaw(CacheKeys.activityProgress(learnerId), {
      'learner_id': learnerId,
      'course': enrollment?.course,
      'unit_index': unitIndex,
      'video_done': (enrollment?.videosCompleted ?? 0) > unitIndex,
      'submission_done': submissionIndex > unitIndex,
      'quiz_done': (enrollment?.quizzesCompleted ?? 0) > unitIndex,
      'pending_xp': 0,
      'ready_to_sync': false,
    });
    return restoreLocalProgress(
      state ?? LearnerStateModel(learnerId: learnerId),
    );
  }

  Future<void> markLocalProgressReady(String learnerId) async {
    final progress = _localCache.getForeverRaw(
      CacheKeys.activityProgress(learnerId),
    );
    if (progress == null) return;
    await _localCache.setForeverRaw(CacheKeys.activityProgress(learnerId), {
      ...progress,
      'ready_to_sync': true,
    });
  }

  Future<void> showHomeCelebration(String learnerId, {required int points}) =>
      _localCache.setForeverRaw(CacheKeys.homeCelebration(learnerId), {
        'show': true,
        'points': points,
      });

  Map<String, dynamic>? readHomeCelebration(String learnerId) =>
      _localCache.getForeverRaw(CacheKeys.homeCelebration(learnerId));

  Future<void> clearHomeCelebration(String learnerId) =>
      _localCache.delete(CacheKeys.homeCelebration(learnerId));

  /// A unit that was finished but not closed (the app stopped): close it now.
  Future<LearnerStateModel?> syncCompletedLocalProgress(
    String learnerId,
  ) async {
    final progress = _localCache.getForeverRaw(
      CacheKeys.activityProgress(learnerId),
    );
    if (progress == null || progress['ready_to_sync'] != true) return null;
    return completeUnitLocally(learnerId);
  }

  Future<void> applyAchievementAward(
    String learnerId,
    String achievement,
    String level,
  ) async {
    final existing = await readCached(learnerId);
    if (existing == null) return;
    existing.upsertAchievement(achievement, level);
    await _localCache.setForeverRaw(
      CacheKeys.learnerState(learnerId),
      existing.toJson(),
    );
  }

  Future<void> invalidate(String learnerId) =>
      _localCache.invalidateLearner(learnerId);
}
