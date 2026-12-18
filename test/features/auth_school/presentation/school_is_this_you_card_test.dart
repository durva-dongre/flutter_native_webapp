import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/auth_school/school_models.dart';
import 'package:tapapp/features/auth_school/presentation/school_is_this_you_card.dart';

/// SL-60's single-match card: its own `_initials` implementation (separate
/// from `SchoolOptionRow`'s), the class-label composition rules, and the
/// masked-phone line.
Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('initials (own private implementation, not shared with SchoolOptionRow)', () {
    testWidgets('one word: a single letter', (tester) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(studentId: 'S1', displayName: 'Asha'),
        )),
      );
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('multi-word: first and last initials, uppercased', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(studentId: 'S1', displayName: 'asha kumar'),
        )),
      );
      expect(find.text('AK'), findsOneWidget);
    });

    testWidgets('empty name: a question mark', (tester) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(studentId: 'S1', displayName: ''),
        )),
      );
      expect(find.text('?'), findsOneWidget);
    });
  });

  testWidgets('renders match.displayName', (tester) async {
    await tester.pumpWidget(
      _app(const SchoolIsThisYouCard(
        match: StudentMatch(studentId: 'S1', displayName: 'Asha Kumar'),
      )),
    );
    expect(find.text('Asha Kumar'), findsOneWidget);
  });

  group('classLabel composition', () {
    testWidgets('grade/division + schoolName: joined with " · "', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(
            studentId: 'S1',
            displayName: 'Asha',
            grade: '7',
            division: 'A',
          ),
          schoolName: 'ZP School, Wagholi',
        )),
      );
      expect(find.text('7A · ZP School, Wagholi'), findsOneWidget);
    });

    testWidgets('grade/division empty, schoolName present: just the school name', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(studentId: 'S1', displayName: 'Priya'),
          schoolName: 'ZP School, Wagholi',
        )),
      );
      expect(find.text('ZP School, Wagholi'), findsOneWidget);
    });

    testWidgets('grade/division present, schoolName null: just the class label', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(
            studentId: 'S1',
            displayName: 'Asha',
            grade: '7',
            division: 'A',
          ),
        )),
      );
      expect(find.text('7A'), findsOneWidget);
    });

    testWidgets('grade/division present, schoolName empty string: just the class label', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(
            studentId: 'S1',
            displayName: 'Asha',
            grade: '7',
            division: 'A',
          ),
          schoolName: '',
        )),
      );
      expect(find.text('7A'), findsOneWidget);
    });

    testWidgets('everything empty: the classLabel Text widget is omitted entirely', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(studentId: 'S1', displayName: 'Asha'),
        )),
      );
      // Only the name Text and (if present) the phone Text should render;
      // there should be no stray empty-string class label line.
      expect(find.text(''), findsNothing);
    });
  });

  group('phoneLine', () {
    testWidgets('renders maskedPhone(phoneLast2) when set and non-empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(
            studentId: 'S1',
            displayName: 'Asha',
            phoneLast2: '89',
          ),
        )),
      );
      expect(find.text('+91 ••••• ••89'), findsOneWidget);
    });

    testWidgets('absent when phoneLast2 is null', (tester) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(studentId: 'S1', displayName: 'Asha'),
        )),
      );
      expect(find.textContaining('••'), findsNothing);
    });

    testWidgets('absent when phoneLast2 is an empty string', (tester) async {
      await tester.pumpWidget(
        _app(const SchoolIsThisYouCard(
          match: StudentMatch(
            studentId: 'S1',
            displayName: 'Asha',
            phoneLast2: '',
          ),
        )),
      );
      expect(find.textContaining('••'), findsNothing);
    });

    testWidgets(
      'a server-search match (no phoneLast2 at all) correctly shows nothing, not a placeholder',
      (tester) async {
        // Mirrors how a StudentMatch.fromJson from search_students never
        // carries phone_last2 (see school_models.dart doc comment).
        final match = StudentMatch.fromJson({
          'student_id': 'S9',
          'display_name': 'Priya',
        });
        await tester.pumpWidget(_app(SchoolIsThisYouCard(match: match)));
        expect(find.textContaining('••'), findsNothing);
      },
    );
  });

  testWidgets('a purple 2px bordered card renders (visual regression guard)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const SchoolIsThisYouCard(
        match: StudentMatch(studentId: 'S1', displayName: 'Asha'),
      )),
    );
    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(SchoolIsThisYouCard),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.border, isNotNull);
    final border = decoration.border! as Border;
    expect(border.top.width, 2);
  });
}