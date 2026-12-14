import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tapapp/core/router/app_routes.dart';
import 'package:tapapp/domain/auth/magic_link_repository.dart';
import 'package:tapapp/domain/auth/auth_provider.dart';
import 'package:tapapp/domain/auth/redeemed_student.dart';
import 'package:tapapp/domain/program_content/program_content_provider.dart';
import 'package:tapapp/features/auth/presentation/profile_select_screen.dart';
import 'package:tapapp/shared/widgets/tap_buddy_disc.dart';

/// QA bugs 1 and 2: the picker must look like the design (M-F1-01): the two
/// logos, the round TAP Buddy picture, "Welcome", "Hi Champ, please select who I
/// will talk to", and one row for each student with the initials, the name,
/// "Class N • subject" and a Select button. No "Play audio": there is no audio
/// in v1.
RedeemedStudent _s(String id, String name, String grade, String course) =>
    RedeemedStudent(
      studentId: id,
      name: name,
      grade: grade,
      points: 0,
      courseId: course,
    );

Future<void> _pump(
  WidgetTester tester, {
  List<RedeemedStudent>? students,
  Map<String, String> courseNames = const {},
  Size size = const Size(375, 812),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        linkRosterProvider.overrideWith(
          (ref) async =>
              students ??
              [
                _s('S1', 'Aarav Kumar', '5', 'C-SCI'),
                _s('S2', 'Ajay Kumar', '8', 'C-FIN'),
              ],
        ),
        courseNameByIdProvider.overrideWith((ref) async => courseNames),
      ],
      child: const MaterialApp(home: ProfileSelectScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeRepo implements MagicLinkRepository {
  _FakeRepo(this.picked);
  final List<String> picked;

  @override
  Future<RedeemedStudent> switchStudent(String studentId) async {
    picked.add(studentId);
    return _s(studentId, 'x', '1', 'c');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('has the welcome picture and the two lines of the design', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Hi Champ! I am TAP Buddy 😊'), findsOneWidget);
    expect(find.text('Who is learning with me today?'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    expect(find.text('Play audio'), findsNothing);
    expect(find.text("Who's learning today?"), findsNothing);
  });

  testWidgets('one row for each student: initials, name, class and subject', (
    tester,
  ) async {
    await _pump(
      tester,
      courseNames: {'C-SCI': 'Science', 'C-FIN': 'Financial Literacy'},
    );
    expect(find.text('AK'), findsNWidgets(2));
    expect(find.text('Aarav Kumar'), findsOneWidget);
    expect(find.text('Ajay Kumar'), findsOneWidget);
    // Class and subject are two texts with a round dot between (Figma).
    expect(find.text('Class 5'), findsOneWidget);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Class 8'), findsOneWidget);
    expect(find.text('Financial Literacy'), findsOneWidget);
    expect(find.text('Select'), findsNWidgets(2));
  });

  testWidgets('a course we do not know shows only the class', (tester) async {
    await _pump(tester);
    expect(find.text('Class 5'), findsOneWidget);
    expect(find.textContaining('•'), findsNothing);
  });

  testWidgets('the rows are a list, not a grid', (tester) async {
    await _pump(tester);
    final a = tester.getTopLeft(find.text('Aarav Kumar'));
    final b = tester.getTopLeft(find.text('Ajay Kumar'));
    expect(b.dx, a.dx, reason: 'same column');
    expect(b.dy, greaterThan(a.dy));
  });

  testWidgets('no student on the phone: says so', (tester) async {
    await _pump(tester, students: const []);
    expect(
      find.text('No student profiles found for this account.'),
      findsOneWidget,
    );
    expect(find.text('Select'), findsNothing);
  });

  // Design notes (Screen 1): the picked row gets a purple border and a
  // "Selected ✓" tag, and a Continue button appears. Select no longer signs the
  // student in at once.
  group('picking a student', () {
    Future<List<String>> pumpWithRouter(WidgetTester tester) async {
      final picked = <String>[];
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final router = GoRouter(
        initialLocation: AppRoutes.profileSelect,
        routes: [
          GoRoute(
            path: AppRoutes.profileSelect,
            builder: (_, _) => const ProfileSelectScreen(),
          ),
          GoRoute(path: AppRoutes.home, builder: (_, _) => const Text('HOME')),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            linkRosterProvider.overrideWith(
              (ref) async => [
                _s('S1', 'Aarav Kumar', '5', 'C-SCI'),
                _s('S2', 'Ajay Kumar', '8', 'C-FIN'),
              ],
            ),
            courseNameByIdProvider.overrideWith((ref) async => {}),
            magicLinkRepositoryProvider.overrideWith(
              (ref) async => _FakeRepo(picked),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return picked;
    }

    testWidgets('nothing is picked at first: no Continue button', (
      tester,
    ) async {
      await pumpWithRouter(tester);
      expect(find.text('Continue'), findsNothing);
      expect(find.text('Selected'), findsNothing);
    });

    testWidgets('Select marks the row and shows Continue, without signing in', (
      tester,
    ) async {
      final picked = await pumpWithRouter(tester);
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();
      expect(find.text('Selected'), findsOneWidget);
      expect(find.text('Select'), findsOneWidget, reason: 'the other row');
      expect(find.text('Continue'), findsOneWidget);
      expect(picked, isEmpty);
      expect(find.text('HOME'), findsNothing);
    });

    testWidgets('the picked row has a purple border', (tester) async {
      await pumpWithRouter(tester);
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('student-S1-selected'));
      expect(row, findsOneWidget);
      final box = tester.widget<Container>(row).decoration as BoxDecoration;
      expect((box.border as Border).top.color, const Color(0xFF5B5BD6));
    });

    testWidgets('picking another student moves the mark', (tester) async {
      await pumpWithRouter(tester);
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('student-S2-selected')), findsOneWidget);
      expect(find.byKey(const ValueKey('student-S1-selected')), findsNothing);
      expect(find.text('Selected'), findsOneWidget);
    });

    testWidgets('Continue signs in the picked student and goes on', (
      tester,
    ) async {
      final picked = await pumpWithRouter(tester);
      await tester.tap(find.text('Select').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(picked, ['S2']);
      expect(find.text('HOME'), findsOneWidget);
    });
  });

  // Figma desktop F1-01 / F1-02 (1440 wide): one 560 column, rows 75 high, the
  // Continue button 560 x 80 and the logos at the two ends of a 1200 container.
  group('desktop (1440)', () {
    const desktop = Size(1440, 1024);

    testWidgets('the column, the rows and the logos have the Figma sizes', (
      tester,
    ) async {
      await _pump(tester, size: desktop);
      final row = find.ancestor(
        of: find.text('Aarav Kumar'),
        matching: find.byType(Container),
      );
      final box = tester.getRect(row.first);
      expect(box.width, 560);
      expect(box.height, 75);
      expect(box.center.dx, 720, reason: 'centred');
      final gap =
          tester.getTopLeft(find.text('Ajay Kumar')).dy -
          tester.getBottomLeft(find.text('Aarav Kumar')).dy;
      expect(gap, greaterThan(0));
      final gov = tester.getRect(
        find.byWidgetPredicate((w) => w is Image && w.width == 97),
      );
      final tap = tester.getRect(
        find.byWidgetPredicate((w) => w is Image && w.width == 275),
      );
      expect(gov.left, 120);
      expect(tap.right, 1320);
    });

    testWidgets('a picked row: 2 px border, Selected chip, Continue 560 x 80', (
      tester,
    ) async {
      await _pump(tester, size: desktop);
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('student-S1-selected'));
      expect(tester.getSize(row), const Size(560, 75));
      final deco = tester.widget<Container>(row).decoration as BoxDecoration;
      expect(deco.color, const Color(0xFFE8E8FB));
      expect(find.text('Selected'), findsOneWidget);
      final button = tester.getRect(find.byType(ElevatedButton));
      expect(button.size, const Size(560, 80));
      final last = find
          .ancestor(
            of: find.text('Ajay Kumar'),
            matching: find.byType(Container),
          )
          .first;
      expect(button.top - tester.getRect(last).bottom, 32);
      expect(tester.getRect(last).top - tester.getRect(row).bottom, 16);
    });

    testWidgets('the phone layout stays for a narrow window', (tester) async {
      await _pump(tester);
      expect(find.text('Select'), findsNWidgets(2));
      expect(find.text('Selected'), findsNothing);
    });
  });

  // Figma M-F1-01 / M-F1-02 (375 wide): 16 side padding, logos 56 x 57 and
  // 150 x 36, a 160 circle in #E6E6FF, rows 343 x 72 with a 16 gap and the
  // Continue button 343 x 56.
  group('mobile (375)', () {
    testWidgets('the logos, the circle and the rows have the Figma sizes', (
      tester,
    ) async {
      await _pump(tester);
      final gov = tester.getRect(
        find.byWidgetPredicate((w) => w is Image && w.width == 56),
      );
      final tap = tester.getRect(
        find.byWidgetPredicate((w) => w is Image && w.width == 150),
      );
      expect([gov.left, gov.top, tap.right], [16, 12, 359]);
      final disc = find.byType(TapBuddyDisc);
      expect(tester.getSize(disc), const Size(160, 160));
      expect(tester.getTopLeft(disc).dy, closeTo(12 + 57.261 + 16, 0.01));
      final rows = [
        for (final n in ['Aarav Kumar', 'Ajay Kumar'])
          tester.getRect(
            find
                .ancestor(of: find.text(n), matching: find.byType(Container))
                .first,
          ),
      ];
      expect(rows[0].size, const Size(343, 72));
      expect(rows[1].top - rows[0].bottom, 16);
    });

    testWidgets('the picked row keeps its size; Continue is 343 x 56', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(find.text('Select').first);
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('student-S1-selected'));
      expect(tester.getSize(row), const Size(343, 72));
      expect(tester.getSize(find.byType(ElevatedButton)), const Size(343, 56));
      expect(find.text('Selected'), findsOneWidget);
    });
  });
}
