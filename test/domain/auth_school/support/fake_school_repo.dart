// Shared JSON builders for the school-auth test suite, so each test file
// doesn't reinvent the same `Map<String, dynamic>` shapes. Mirrors the
// field names `SchoolAuthRepository` and `school_models.dart` actually
// read (see those files for the canonical shape).
library;

Map<String, dynamic> schoolInfoJson({
  String schoolToken = 'tok',
  String schoolName = 'ZP School, Wagholi',
  int expiresIn = 3600,
}) => {
  'school_token': schoolToken,
  'school_name': schoolName,
  'expires_in': expiresIn,
};

// ignore_for_file: use_null_aware_elements
// The `if (x != null) 'key': x` map-entry style below intentionally matches
// `school_models.dart`'s own `toJson()` methods (the canonical shape these
// builders mirror) rather than the newer null-aware-element spread form, so
// a reader comparing a builder here against the real model's `toJson()`
// sees the same pattern in both places.

Map<String, dynamic> schoolClassJson({
  String classId = 'C1',
  String grade = '7',
  String division = 'A',
  String? teacherName,
  String? courseVerticalName,
}) => {
  'class_id': classId,
  'grade': grade,
  'division': division,
  if (teacherName != null) 'teacher_name': teacherName,
  if (courseVerticalName != null) 'course_vertical_name': courseVerticalName,
};

Map<String, dynamic> rosterStudentJson({
  required String studentId,
  required String name1,
  String? phoneLast2,
}) => {
  'student_id': studentId,
  'name1': name1,
  if (phoneLast2 != null) 'phone_last2': phoneLast2,
};

Map<String, dynamic> studentMatchJson({
  required String studentId,
  required String displayName,
  String? grade,
  String? division,
}) => {
  'student_id': studentId,
  'display_name': displayName,
  if (grade != null) 'grade': grade,
  if (division != null) 'division': division,
};

Map<String, dynamic> schoolLoginResultJson({
  String token = 'student-tok',
  required String studentId,
  required String name,
  required String grade,
  int points = 0,
  String? pointsTier,
  String? currentLearningUnit,
  List<String> completedActivities = const [],
  String? schoolId,
  String? schoolName,
  String? courseId,
  String? language,
}) => {
  'token': token,
  'student_id': studentId,
  'name': name,
  'grade': grade,
  'points': points,
  if (pointsTier != null) 'points_tier': pointsTier,
  if (currentLearningUnit != null) 'current_learning_unit': currentLearningUnit,
  'completed_activities': completedActivities,
  if (schoolId != null) 'school_id': schoolId,
  if (schoolName != null) 'school_name': schoolName,
  if (courseId != null) 'course_id': courseId,
  if (language != null) 'language': language,
};