import '../auth/redeemed_student.dart';

/// One class, as `/auth/school/find_class_by_code` returns it (v5). There is
/// no more "list of classes" from `resolve` -- a class is only ever reached
/// by typing its code, so every [SchoolClass] in the app now comes from that
/// one call. [teacherName] and [courseVerticalName] are shown back to the
/// student as confirmation ("Is this your class?") before they carry on.
class SchoolClass {
  const SchoolClass({
    required this.classId,
    required this.grade,
    required this.division,
    this.teacherName,
    this.courseVerticalName,
  });

  final String classId;
  final String grade;
  final String division;
  final String? teacherName;
  final String? courseVerticalName;

  factory SchoolClass.fromJson(Map<String, dynamic> json) => SchoolClass(
    classId: (json['class_id'] ?? '').toString(),
    grade: (json['grade'] ?? '').toString(),
    division: (json['division'] ?? '').toString(),
    teacherName: (json['teacher_name'] as String?)?.trim().isEmpty ?? true
        ? null
        : (json['teacher_name'] as String).trim(),
    courseVerticalName:
        (json['course_vertical_name'] as String?)?.trim().isEmpty ?? true
        ? null
        : (json['course_vertical_name'] as String).trim(),
  );

  Map<String, dynamic> toJson() => {
    'class_id': classId,
    'grade': grade,
    'division': division,
    if (teacherName != null) 'teacher_name': teacherName,
    if (courseVerticalName != null) 'course_vertical_name': courseVerticalName,
  };
}

/// What `/auth/school/resolve` gives back (v5: no `classes` any more -- every
/// class is now found by code, see [SchoolClass]). The [schoolToken] is only
/// for this sign-in flow; see `SchoolAuthRepository.restoreSession` for how
/// it is reused on the same device without another network call.
class SchoolInfo {
  const SchoolInfo({
    required this.schoolToken,
    required this.schoolName,
    required this.expiresIn,
  });

  final String schoolToken;
  final String schoolName;
  final int expiresIn;

  factory SchoolInfo.fromJson(Map<String, dynamic> json) => SchoolInfo(
    schoolToken: (json['school_token'] as String?) ?? '',
    schoolName: (json['school_name'] as String?) ?? '',
    expiresIn: (json['expires_in'] as num?)?.toInt() ?? 0,
  );
}

/// A school resolved earlier on this device, read back from secure storage
/// (see `SchoolAuthRepository.restoreSession`). Lets a shared lab computer
/// stay "signed in" to the same school across many students.
class SchoolSession {
  const SchoolSession({required this.schoolId, required this.info});

  final String schoolId;
  final SchoolInfo info;
}

/// One row of a class's full roster, as `/auth/school/get_class_roster`
/// returns it. Cached on-device (see `SchoolAuthRepository.cachedRoster`) so
/// the name search can filter it instantly, offline, before ever calling
/// `search_students` on the server.
class RosterStudent {
  const RosterStudent({
    required this.studentId,
    required this.name1,
    this.phoneLast2,
  });

  final String studentId;
  final String name1;
  final String? phoneLast2;

  factory RosterStudent.fromJson(Map<String, dynamic> json) => RosterStudent(
    studentId: (json['student_id'] ?? '').toString(),
    name1: (json['name1'] ?? '').toString(),
    phoneLast2: (json['phone_last2'] as String?)?.toString(),
  );

  Map<String, dynamic> toJson() => {
    'student_id': studentId,
    'name1': name1,
    if (phoneLast2 != null) 'phone_last2': phoneLast2,
  };

  /// A roster row looks enough like a [StudentMatch] to show in the same
  /// confirm list -- a local-search hit never carries `found_via` from the
  /// server, so it is always tagged [MatchSource.classRoster] (that is where
  /// the cached roster came from). [phoneLast2] rides along too: the roster
  /// is the only source that ever has it (`search_students`'s own rows are
  /// just `{student_id, display_name}` -- see [StudentMatch]), so a match
  /// built from anywhere else always carries a null [StudentMatch.phoneLast2]
  /// and that's expected, not a bug.
  StudentMatch toStudentMatch() => StudentMatch(
    studentId: studentId,
    displayName: name1,
    phoneLast2: phoneLast2,
  );
}

/// A student a search found ("is this you?"). [grade] and [division] are
/// only set when the server actually sends them -- `search_students`'s rows
/// are just `{student_id, display_name}`, so a server-found match usually
/// has neither; a cached-roster hit (see [RosterStudent.toStudentMatch])
/// never has them either, since the class is already known from context.
/// [phoneLast2] is likewise only ever set by [RosterStudent.toStudentMatch]
/// -- the server's `search_students` response has no phone field at all
/// (API reference v5, step 4), so a server-search match's [phoneLast2] is
/// always null and the UI simply shows nothing for it in that case, rather
/// than a wrong or stale value.
class StudentMatch {
  const StudentMatch({
    required this.studentId,
    required this.displayName,
    this.grade,
    this.division,
    this.phoneLast2,
  });

  final String studentId;
  final String displayName;
  final String? grade;
  final String? division;
  final String? phoneLast2;

  factory StudentMatch.fromJson(Map<String, dynamic> json) => StudentMatch(
    studentId: (json['student_id'] ?? '').toString(),
    displayName: ((json['display_name'] ?? json['name']) as String?) ?? '',
    grade: json['grade']?.toString(),
    division: json['division']?.toString(),
    // Not part of search_students's response shape -- present only if a
    // future server version adds it; harmless to read defensively.
    phoneLast2: json['phone_last2']?.toString(),
  );
}

/// The compact "7A" / "9B" form of a class: grade and division run together
/// with nothing between them -- short enough for a choice tile, and what a
/// teacher reads at a glance.
String classShortLabel(String grade, String division) {
  final g = grade.trim();
  final d = division.trim();
  if (g.isEmpty) return d;
  if (d.isEmpty) return g;
  return '$g$d';
}

/// Where a [StudentMatch] came from. `search_students`'s own `found_via`
/// field drives this now, not which button the student pressed: `confirm`
/// is passed straight back whatever the search said, so the Worker's "is
/// this student already on another active class?" guard runs exactly when
/// it needs to (only for `schoolSearch`).
enum MatchSource {
  classRoster,
  schoolSearch;

  /// Parses `search_students`'s `found_via` string. Anything unrecognised
  /// falls back to [schoolSearch] -- the safer side, since that is the one
  /// the Worker actually runs its conflict guard for.
  static MatchSource fromJson(String? value) =>
      value == 'class_roster' ? MatchSource.classRoster : MatchSource.schoolSearch;

  String toJson() =>
      this == MatchSource.classRoster ? 'class_roster' : 'school_search';
}

/// `search_students`'s whole response: the matches it found, together with
/// which bucket they came from -- the server decides this now, not the
/// client (see [MatchSource]).
class StudentSearchResult {
  const StudentSearchResult({required this.matches, required this.foundVia});

  final List<StudentMatch> matches;
  final MatchSource foundVia;

  factory StudentSearchResult.fromJson(Map<String, dynamic> json) =>
      StudentSearchResult(
        matches: (json['results'] as List? ?? const [])
            .whereType<Map>()
            .map((m) => StudentMatch.fromJson(Map<String, dynamic>.from(m)))
            .toList(),
        foundVia: MatchSource.fromJson(json['found_via'] as String?),
      );
}

/// The signed-in student, as `/auth/school/confirm` returns it. The token
/// goes to secure storage and the profile goes to the cache, the same as a
/// magic-link sign-in.
///
/// Note: this result intentionally carries no separate collectible-currency
/// field beyond [points] / [pointsTier] -- the app's reward model is
/// points-only, so nothing else is parsed or stored here.
class SchoolLoginResult {
  const SchoolLoginResult({
    required this.token,
    required this.studentId,
    required this.name,
    required this.grade,
    this.points = 0,
    this.pointsTier,
    this.currentLearningUnit,
    this.completedActivities = const [],
    this.lastActivityType,
    this.schoolId,
    this.schoolName,
    this.courseId,
    this.language,
  });

  final String token;
  final String studentId;
  final String name;
  final String grade;
  final int points;
  final String? pointsTier;
  final String? currentLearningUnit;
  final List<String> completedActivities;
  final String? lastActivityType;
  final String? schoolId;
  final String? schoolName;
  final String? courseId;
  final String? language;

  factory SchoolLoginResult.fromJson(Map<String, dynamic> json) =>
      SchoolLoginResult(
        token: (json['token'] as String?) ?? '',
        studentId: (json['student_id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        grade: (json['grade'] ?? '').toString(),
        points: (json['points'] as num?)?.toInt() ?? 0,
        pointsTier: json['points_tier'] as String?,
        currentLearningUnit: json['current_learning_unit'] as String?,
        completedActivities: (json['completed_activities'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
        lastActivityType: json['last_activity_type'] as String?,
        schoolId: json['school_id'] as String?,
        schoolName: json['school_name'] as String?,
        courseId: json['course_id'] as String?,
        language: json['language'] as String?,
      );

  /// The same shape the magic link gives, so the rest of the app cannot tell
  /// which door the student came through.
  RedeemedStudent toRedeemedStudent() => RedeemedStudent(
    studentId: studentId,
    name: name,
    grade: grade,
    points: points,
    pointsTier: pointsTier,
    currentLearningUnit: currentLearningUnit,
    courseId: courseId,
    language: language,
    schoolName: schoolName,
  );
}