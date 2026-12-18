import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/auth_school/presentation/school_class_app_bar.dart';
import 'package:tapapp/features/auth_school/presentation/school_widgets.dart';

/// `SchoolClassAppBar` (the bar shared by SL-40 and SL-60) and
/// `SchoolClassStepLayout` (its surrounding page frame).
Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  group('SchoolClassAppBar', () {
    testWidgets('preferredSize.height == 64', (tester) async {
      const bar = SchoolClassAppBar(classLabel: '7B', schoolName: 'ZP School');
      expect(bar.preferredSize.height, 64);
    });

    testWidgets('title is "classLabel · schoolName" when both non-empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(
              classLabel: 'Class 7B',
              schoolName: 'ZP School, Wagholi',
            ),
          ),
        ),
      );
      expect(find.text('Class 7B · ZP School, Wagholi'), findsOneWidget);
    });

    testWidgets('classLabel only when schoolName is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(classLabel: 'Class 7B', schoolName: ''),
          ),
        ),
      );
      expect(find.text('Class 7B'), findsOneWidget);
    });

    testWidgets('schoolName only when classLabel is empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(classLabel: '', schoolName: 'ZP School'),
          ),
        ),
      );
      expect(find.text('ZP School'), findsOneWidget);
    });

    testWidgets('an empty string, with no stray " · ", when both empty', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(appBar: SchoolClassAppBar(classLabel: '', schoolName: '')),
        ),
      );
      expect(find.text(''), findsOneWidget);
      expect(find.textContaining('·'), findsNothing);
    });

    testWidgets('a provided onBack is called on tap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(
              classLabel: '7B',
              schoolName: 'ZP School',
              onBack: () => taps++,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('school-bar-back')));
      expect(taps, 1);
    });

    testWidgets('no onBack: tapping back pops the route', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      appBar: SchoolClassAppBar(
                        classLabel: '7B',
                        schoolName: 'ZP School',
                      ),
                      body: Text('PUSHED PAGE'),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('PUSHED PAGE'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('school-bar-back')));
      await tester.pumpAndSettle();
      expect(find.text('PUSHED PAGE'), findsNothing);
    });

    testWidgets('the title sits left-aligned, not dead-centre in the bar', (
      tester,
    ) async {
      await _setSize(tester, const Size(400, 800));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(classLabel: '7B', schoolName: 'ZP'),
          ),
        ),
      );
      final back = tester.getRect(
        find.byKey(const ValueKey('school-bar-back')),
      );
      final title = tester.getTopLeft(find.text('7B · ZP'));
      final barCenterX = 400 / 2;
      // The title starts right after the back button, well left of the
      // geometric centre of the whole bar.
      expect(title.dx, greaterThan(back.right));
      expect(title.dx, lessThan(barCenterX));
    });

    testWidgets('a very long title truncates with ellipsis, no overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(
              classLabel: 'Class 7B with a very long division name indeed',
              schoolName:
                  'A Really Long School Name That Does Not Fit On One Line At All',
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(SchoolClassAppBar),
          matching: find.byType(Text),
        ),
      );
      expect(text.overflow, TextOverflow.ellipsis);
      expect(text.maxLines, 1);
    });

    testWidgets('both logo tiles render with the two expected assets', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            appBar: SchoolClassAppBar(classLabel: '7B', schoolName: 'ZP'),
          ),
        ),
      );
      final images = tester
          .widgetList<Image>(find.byType(Image))
          .map((i) => (i.image as AssetImage).assetName)
          .toList();
      expect(images, contains('assets/logos/gov-logo.png'));
      expect(images, contains('assets/logos/tap-otherLogo.png'));
      final govTile = tester.widget<Image>(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              (w.image as AssetImage).assetName == 'assets/logos/gov-logo.png',
        ),
      );
      final tapTile = tester.widget<Image>(
        find.byWidgetPredicate(
          (w) =>
              w is Image &&
              (w.image as AssetImage).assetName ==
                  'assets/logos/tap-otherLogo.png',
        ),
      );
      expect(govTile.width, 42);
      expect(tapTile.width, 48);
      expect(govTile.height, isNull); // height set on the surrounding tile
    });
  });

  group('SchoolClassStepLayout', () {
    testWidgets('renders SchoolClassAppBar with the given details', (
      tester,
    ) async {
      var backs = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'Find your name',
            prompt: 'Then select your name.',
            onBack: () => backs++,
            children: const [],
          ),
        ),
      );
      expect(find.byType(SchoolClassAppBar), findsOneWidget);
      expect(find.text('7B · ZP School'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('school-bar-back')));
      expect(backs, 1);
    });

    testWidgets('renders title centred, prompt below it', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'Find your name',
            prompt: 'Then select your name.',
            children: const [],
          ),
        ),
      );
      final title = tester.getTopLeft(find.text('Find your name'));
      final prompt = tester.getTopLeft(find.text('Then select your name.'));
      expect(title.dy, lessThan(prompt.dy));
    });

    testWidgets('showHearAgain: true (default) renders the pill', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            children: const [],
          ),
        ),
      );
      expect(find.text('Hear again'), findsOneWidget);
    });

    testWidgets('showHearAgain: false omits the pill', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            showHearAgain: false,
            children: const [],
          ),
        ),
      );
      expect(find.text('Hear again'), findsNothing);
    });

    testWidgets('errorText present renders SchoolErrorBanner; absent does not', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            errorText: 'Oops',
            children: const [],
          ),
        ),
      );
      expect(find.byType(SchoolErrorBanner), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            children: const [],
          ),
        ),
      );
      expect(find.byType(SchoolErrorBanner), findsNothing);
    });

    testWidgets('children render in order after the heading block', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            children: const [Text('CHILD-A'), Text('CHILD-B')],
          ),
        ),
      );
      final promptY = tester.getTopLeft(find.text('P')).dy;
      final aY = tester.getTopLeft(find.text('CHILD-A')).dy;
      final bY = tester.getTopLeft(find.text('CHILD-B')).dy;
      expect(promptY, lessThan(aY));
      expect(aY, lessThan(bY));
    });

    testWidgets('hear-again pill tap invokes onHearAgain without throwing', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            onHearAgain: () => taps++,
            children: const [],
          ),
        ),
      );
      await tester.tap(find.text('Hear again'));
      expect(taps, 1);
    });

    testWidgets('omitted onHearAgain defaults to a no-op; tap does not throw', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            children: const [],
          ),
        ),
      );
      await tester.tap(find.text('Hear again'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('max width constraint (560) applied on a wide desktop', (
      tester,
    ) async {
      await _setSize(tester, const Size(1440, 900));
      await tester.pumpWidget(
        MaterialApp(
          home: SchoolClassStepLayout(
            classLabel: '7B',
            schoolName: 'ZP School',
            title: 'T',
            prompt: 'P',
            children: const [],
          ),
        ),
      );
      final constrained = tester.widgetList<ConstrainedBox>(
        find.byType(ConstrainedBox),
      );
      expect(
        constrained.any((c) => c.constraints.maxWidth == 560),
        isTrue,
        reason: 'SchoolClassStepLayout caps its body at 560, same as SchoolStepLayout on desktop',
      );
    });
  });
}