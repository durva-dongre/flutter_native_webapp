import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/auth_school/school_models.dart';

/// `school_models.dart`'s pure data classes: JSON parsing, defaulting,
/// trimming and the small derived helpers (`classShortLabel`, the
/// `toStudentMatch` / `toRedeemedStudent` conversions).
///
/// Note on `SchoolLoginResult`: this model intentionally carries no "gems"
/// currency -- the app's reward model is points-only (`points` /
/// `pointsTier`). There is no `.gems` getter on this class at all, so this
/// file never references one, even inside a `throwsNoSuchMethodError`-style
/// assertion -- doing so would not compile. Instead, the contract this model
/// actually offers is tested directly: an unrecognised `gems` key in the raw
/// JSON is simply ignored by `fromJson`, and `points` is read normally.
void main() {
  group('SchoolClass', () {
    test('fromJson coerces numeric grade/division to strings', () {
      final c = SchoolClass.fromJson({
        'class_id': 'C1',
        'grade': 7,
        'division': 'A',
      });
      expect(c.classId, 'C1');
      expect(c.grade, '7');
      expect(c.division, 'A');
    });

    test('teacherName and courseVerticalName are null when absent', () {
      final c = SchoolClass.fromJson({
        'class_id': 'C1',
        'grade': '7',
        'division': 'A',
      });
      expect(c.teacherName, isNull);
      expect(c.courseVerticalName, isNull);
    });

    test('teacherName and courseVerticalName are null when blank', () {
      final c = SchoolClass.fromJson({
        'class_id': 'C1',
        'grade': '7',
        'division': 'A',
        'teacher_name': '   ',
        'course_vertical_name': '',
      });
      expect(c.teacherName, isNull);
      expect(c.courseVerticalName, isNull);
    });

    test('teacherName and courseVerticalName are trimmed when present', () {
      final c = SchoolClass.fromJson({
        'class_id': 'C1',
        'grade': '7',
        'division': 'A',
        'teacher_name': '  Mrs Gupta  ',
        'course_vertical_name': ' Science ',
      });
      expect(c.teacherName, 'Mrs Gupta');
      expect(c.courseVerticalName, 'Science');
    });

    test('class_id/grade/division missing default to empty strings', () {
      final c = SchoolClass.fromJson(const {});
      expect(c.classId, '');
      expect(c.grade, '');
      expect(c.division, '');
    });

    test('toJson omits optional fields when null', () {
      const c = SchoolClass(classId: 'C1', grade: '7', division: 'A');
      final json = c.toJson();
      expect(json.containsKey('teacher_name'), isFalse);
      expect(json.containsKey('course_vertical_name'), isFalse);
      expect(json, {'class_id': 'C1', 'grade': '7', 'division': 'A'});
    });

    test('toJson includes optional fields when set', () {
      const c = SchoolClass(
        classId: 'C1',
        grade: '7',
        division: 'A',
        teacherName: 'Mrs Gupta',
        courseVerticalName: 'Science',
      );
      expect(c.toJson(), {
        'class_id': 'C1',
        'grade': '7',
        'division': 'A',
        'teacher_name': 'Mrs Gupta',
        'course_vertical_name': 'Science',
      });
    });

    test('fromJson(toJson(x)) round-trips the required fields', () {
      const c = SchoolClass(
        classId: 'C1',
        grade: '7',
        division: 'A',
        teacherName: 'Mrs Gupta',
        courseVerticalName: 'Science',
      );
      final roundTripped = SchoolClass.fromJson(c.toJson());
      expect(roundTripped.classId, c.classId);
      expect(roundTripped.grade, c.grade);
      expect(roundTripped.division, c.division);
      expect(roundTripped.teacherName, c.teacherName);
      expect(roundTripped.courseVerticalName, c.courseVerticalName);
    });
  });

  group('SchoolInfo', () {
    test('fromJson defaults missing fields', () {
      final info = SchoolInfo.fromJson(const {});
      expect(info.schoolToken, '');
      expect(info.schoolName, '');
      expect(info.expiresIn, 0);
    });

    test('fromJson reads every field, expires_in as either int or double', () {
      final a = SchoolInfo.fromJson({
        'school_token': 'tok',
        'school_name': 'ZP School',
        'expires_in': 3600,
      });
      final b = SchoolInfo.fromJson({
        'school_token': 'tok',
        'school_name': 'ZP School',
        'expires_in': 3600.0,
      });
      expect(a.schoolToken, 'tok');
      expect(a.schoolName, 'ZP School');
      expect(a.expiresIn, 3600);
      expect(b.expiresIn, 3600);
    });

    test('a null school_token/school_name default to empty strings, not "null"', () {
      final info = SchoolInfo.fromJson({
        'school_token': null,
        'school_name': null,
        'expires_in': 100,
      });
      expect(info.schoolToken, '');
      expect(info.schoolName, '');
    });
  });

  group('SchoolSession', () {
    test('holds the schoolId and info it was constructed with', () {
      const info = SchoolInfo(
        schoolToken: 'tok',
        schoolName: 'ZP School',
        expiresIn: 3600,
      );
      const session = SchoolSession(schoolId: 'SC1234', info: info);
      expect(session.schoolId, 'SC1234');
      expect(session.info, same(info));
    });
  });

  group('RosterStudent', () {
    test('fromJson: phoneLast2 is null when absent', () {
      final r = RosterStudent.fromJson({'student_id': 'S1', 'name1': 'Asha'});
      expect(r.phoneLast2, isNull);
    });

    test('fromJson: missing student_id/name1 default to empty strings', () {
      final r = RosterStudent.fromJson(const {});
      expect(r.studentId, '');
      expect(r.name1, '');
    });

    test('toJson round trips and omits phone_last2 when null', () {
      const r = RosterStudent(studentId: 'S1', name1: 'Asha');
      expect(r.toJson(), {'student_id': 'S1', 'name1': 'Asha'});
    });

    test('toJson includes phone_last2 when set', () {
      const r = RosterStudent(studentId: 'S1', name1: 'Asha', phoneLast2: '89');
      expect(r.toJson(), {
        'student_id': 'S1',
        'name1': 'Asha',
        'phone_last2': '89',
      });
    });

    test('toStudentMatch carries studentId, name and phone, never grade/division', () {
      const r = RosterStudent(studentId: 'S1', name1: 'Asha', phoneLast2: '89');
      final m = r.toStudentMatch();
      expect(m.studentId, 'S1');
      expect(m.displayName, 'Asha');
      expect(m.phoneLast2, '89');
      expect(m.grade, isNull);
      expect(m.division, isNull);
    });

    test('toStudentMatch: a roster row with no phone carries phoneLast2 null', () {
      const r = RosterStudent(studentId: 'S1', name1: 'Asha');
      expect(r.toStudentMatch().phoneLast2, isNull);
    });

    test('fromJson(toJson(x)) round-trips every field', () {
      const r = RosterStudent(studentId: 'S1', name1: 'Asha', phoneLast2: '89');
      final roundTripped = RosterStudent.fromJson(r.toJson());
      expect(roundTripped.studentId, 'S1');
      expect(roundTripped.name1, 'Asha');
      expect(roundTripped.phoneLast2, '89');
    });
  });

  group('StudentMatch', () {
    test('fromJson prefers display_name over name', () {
      final m = StudentMatch.fromJson({
        'student_id': 'S1',
        'display_name': 'Asha K',
        'name': 'Asha Kumar',
      });
      expect(m.displayName, 'Asha K');
    });

    test('fromJson falls back to name when display_name is absent', () {
      final m = StudentMatch.fromJson({'student_id': 'S1', 'name': 'Asha'});
      expect(m.displayName, 'Asha');
    });

    test('fromJson: displayName defaults to empty when neither key is present', () {
      final m = StudentMatch.fromJson({'student_id': 'S1'});
      expect(m.displayName, '');
    });

    test('fromJson: grade/division are null when absent, stringified when given', () {
      final empty = StudentMatch.fromJson({
        'student_id': 'S1',
        'display_name': 'Asha',
      });
      expect(empty.grade, isNull);
      expect(empty.division, isNull);

      final withGrade = StudentMatch.fromJson({
        'student_id': 'S1',
        'display_name': 'Asha',
        'grade': 7,
        'division': 'A',
      });
      expect(withGrade.grade, '7');
      expect(withGrade.division, 'A');
    });

    test(
      'fromJson: phone_last2 is read defensively when present (not part '
      "of search_students' real response shape, see the class doc)",
      () {
        final m = StudentMatch.fromJson({
          'student_id': 'S1',
          'display_name': 'Asha',
          'phone_last2': '89',
        });
        expect(m.phoneLast2, '89');
      },
    );

    test(
      'fromJson: phone_last2 is null when absent, matching a real '
      'search_students row',
      () {
        final m = StudentMatch.fromJson({
          'student_id': 'S1',
          'display_name': 'Asha',
        });
        expect(m.phoneLast2, isNull);
      },
    );

    test('a const StudentMatch can be built directly for test fixtures', () {
      const m = StudentMatch(studentId: 'S1', displayName: 'Asha');
      expect(m.studentId, 'S1');
      expect(m.displayName, 'Asha');
      expect(m.grade, isNull);
      expect(m.division, isNull);
      expect(m.phoneLast2, isNull);
    });
  });

  group('classShortLabel', () {
    test('joins grade and division with nothing between', () {
      expect(classShortLabel('7', 'A'), '7A');
    });

    test('grade only', () {
      expect(classShortLabel('7', ''), '7');
    });

    test('division only', () {
      expect(classShortLabel('', 'A'), 'A');
    });

    test('both empty', () {
      expect(classShortLabel('', ''), '');
    });

    test('trims whitespace from both sides', () {
      expect(classShortLabel(' 7 ', ' A '), '7A');
    });

    test('trims whitespace-only grade/division down to empty', () {
      expect(classShortLabel('   ', 'A'), 'A');
      expect(classShortLabel('7', '   '), '7');
    });
  });

  group('MatchSource', () {
    test('fromJson parses both known values', () {
      expect(MatchSource.fromJson('class_roster'), MatchSource.classRoster);
      expect(MatchSource.fromJson('school_search'), MatchSource.schoolSearch);
    });

    test('fromJson falls back to schoolSearch for null or unknown', () {
      expect(MatchSource.fromJson(null), MatchSource.schoolSearch);
      expect(MatchSource.fromJson('garbage'), MatchSource.schoolSearch);
      expect(MatchSource.fromJson(''), MatchSource.schoolSearch);
    });

    test('toJson round trips both values', () {
      expect(MatchSource.classRoster.toJson(), 'class_roster');
      expect(MatchSource.schoolSearch.toJson(), 'school_search');
    });

    test('fromJson(toJson(x)) is the identity for every enum value', () {
      for (final source in MatchSource.values) {
        expect(MatchSource.fromJson(source.toJson()), source);
      }
    });
  });

  group('StudentSearchResult', () {
    test('parses matches and found_via', () {
      final r = StudentSearchResult.fromJson({
        'results': [
          {'student_id': 'S1', 'display_name': 'Asha'},
          {'student_id': 'S2', 'display_name': 'Manu'},
        ],
        'found_via': 'class_roster',
      });
      expect(r.matches.map((m) => m.studentId), ['S1', 'S2']);
      expect(r.foundVia, MatchSource.classRoster);
    });

    test('an absent results list is an empty list, not a crash', () {
      final r = StudentSearchResult.fromJson({'found_via': 'school_search'});
      expect(r.matches, isEmpty);
      expect(r.foundVia, MatchSource.schoolSearch);
    });

    test('a non-Map entry in results is skipped', () {
      final r = StudentSearchResult.fromJson({
        'results': [
          {'student_id': 'S1', 'display_name': 'Asha'},
          'not a map',
          42,
          null,
        ],
        'found_via': 'school_search',
      });
      expect(r.matches, hasLength(1));
      expect(r.matches.single.studentId, 'S1');
    });

    test('an absent found_via defaults to schoolSearch', () {
      final r = StudentSearchResult.fromJson(const {});
      expect(r.foundVia, MatchSource.schoolSearch);
      expect(r.matches, isEmpty);
    });
  });

  group('SchoolLoginResult', () {
    test('fromJson defaults every optional field on a minimal payload', () {
      final r = SchoolLoginResult.fromJson({
        'token': 'tok',
        'student_id': 'S1',
        'name': 'Asha',
        'grade': '5',
      });
      expect(r.points, 0);
      expect(r.pointsTier, isNull);
      expect(r.currentLearningUnit, isNull);
      expect(r.completedActivities, isEmpty);
      expect(r.lastActivityType, isNull);
      expect(r.schoolId, isNull);
      expect(r.schoolName, isNull);
      expect(r.courseId, isNull);
      expect(r.language, isNull);
    });

    test(
      'fromJson defaults token/student_id/name/grade to empty strings '
      'when absent entirely',
      () {
        final r = SchoolLoginResult.fromJson(const {});
        expect(r.token, '');
        expect(r.studentId, '');
        expect(r.name, '');
        expect(r.grade, '');
      },
    );

    test('grade is coerced to a string from a numeric payload', () {
      final r = SchoolLoginResult.fromJson({
        'token': 'tok',
        'student_id': 'S1',
        'name': 'Asha',
        'grade': 5,
      });
      expect(r.grade, '5');
    });

    test(
      'an unrecognised field on the payload (e.g. a "gems" key some other '
      'client version might send) is simply ignored by fromJson: this model '
      'has no gem currency anywhere on it, only points',
      () {
        final r = SchoolLoginResult.fromJson({
          'token': 'tok',
          'student_id': 'S1',
          'name': 'Asha',
          'grade': '5',
          'gems': 2, // unknown key -- must not throw, must not be read
          'points': 7,
        });
        expect(r.points, 7);
        // Deliberately not asserting on `.gems` in any form (not even via
        // throwsNoSuchMethodError / dynamic access): SchoolLoginResult has
        // no such member, and referencing one -- even dynamically -- is not
        // part of this model's contract and must not appear in this suite.
      },
    );

    test('fromJson reads a full payload', () {
      final r = SchoolLoginResult.fromJson({
        'token': 'tok',
        'student_id': 'S1',
        'name': 'Asha',
        'grade': '5',
        'points': 300,
        'points_tier': 'bronze',
        'current_learning_unit': 'LU-1',
        'completed_activities': ['video', 'quiz'],
        'last_activity_type': 'video',
        'school_id': 'SC1234',
        'school_name': 'ZP School, Wagholi',
        'course_id': 'CRS-1',
        'language': 'hi',
      });
      expect(r.token, 'tok');
      expect(r.studentId, 'S1');
      expect(r.name, 'Asha');
      expect(r.grade, '5');
      expect(r.points, 300);
      expect(r.pointsTier, 'bronze');
      expect(r.currentLearningUnit, 'LU-1');
      expect(r.completedActivities, ['video', 'quiz']);
      expect(r.lastActivityType, 'video');
      expect(r.schoolId, 'SC1234');
      expect(r.schoolName, 'ZP School, Wagholi');
      expect(r.courseId, 'CRS-1');
      expect(r.language, 'hi');
    });

    test('completed_activities elements are stringified defensively', () {
      final r = SchoolLoginResult.fromJson({
        'token': 'tok',
        'student_id': 'S1',
        'name': 'Asha',
        'grade': '5',
        'completed_activities': ['video', 1, true],
      });
      expect(r.completedActivities, ['video', '1', 'true']);
    });

    test('an absent completed_activities list is an empty list, not a crash', () {
      final r = SchoolLoginResult.fromJson({
        'token': 'tok',
        'student_id': 'S1',
        'name': 'Asha',
        'grade': '5',
      });
      expect(r.completedActivities, isEmpty);
    });

    test(
      "toRedeemedStudent maps the student fields 1:1, nothing "
      'school-specific leaks except schoolName',
      () {
        final r = SchoolLoginResult.fromJson({
          'token': 'tok',
          'student_id': 'S1',
          'name': 'Asha',
          'grade': '5',
          'points': 300,
          'points_tier': 'bronze',
          'current_learning_unit': 'LU-1',
          'course_id': 'CRS-1',
          'language': 'hi',
          'school_name': 'ZP School, Wagholi',
          'school_id': 'SC1234', // present on the result, but not on the student
        });
        final student = r.toRedeemedStudent();
        expect(student.studentId, 'S1');
        expect(student.name, 'Asha');
        expect(student.grade, '5');
        expect(student.points, 300);
        expect(student.pointsTier, 'bronze');
        expect(student.currentLearningUnit, 'LU-1');
        expect(student.courseId, 'CRS-1');
        expect(student.language, 'hi');
        expect(student.schoolName, 'ZP School, Wagholi');
      },
    );

    test(
      'toRedeemedStudent on a minimal result defaults the same way '
      'the result itself does',
      () {
        final r = SchoolLoginResult.fromJson({
          'token': 'tok',
          'student_id': 'S1',
          'name': 'Asha',
          'grade': '5',
        });
        final student = r.toRedeemedStudent();
        expect(student.points, 0);
        expect(student.pointsTier, isNull);
        expect(student.currentLearningUnit, isNull);
        expect(student.courseId, isNull);
        expect(student.language, isNull);
        expect(student.schoolName, isNull);
      },
    );
  });
}