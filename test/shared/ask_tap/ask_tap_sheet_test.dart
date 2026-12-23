import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/profile/student_language_provider.dart';
import 'package:tapapp/domain/tap_buddy/tap_buddy_provider.dart';
import 'package:tapapp/domain/tap_buddy/tap_buddy_repository.dart';
import 'package:tapapp/shared/ask_tap/ask_tap_sheet.dart';
import 'package:tapapp/shared/widgets/app_icon.dart';

class _FakeRepo implements TapBuddyRepository {
  final asked = <(String, Map<String, Object?>)>[];

  @override
  Future<String> ask(
    String message, {
    required Map<String, Object?> context,
  }) async {
    asked.add((message, context));
    return 'Tap Add my work.';
  }
}

Future<_FakeRepo> _pump(
  WidgetTester tester, {
  bool fromActivity = false,
}) async {
  tester.view.physicalSize = const Size(500, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  final repo = _FakeRepo();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tapBuddyRepositoryProvider.overrideWithValue(repo),
        studentLanguageProvider.overrideWithValue('hi'),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: AskTapSheet(
            studentName: 'Aarav Kumar',
            screen: 'activity',
            extra: const {'step': 'make'},
            fromActivity: fromActivity,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return repo;
}

/// Design M-S-06, M-D-01 and M-D-02. The chat is free: no prepared questions.
void main() {
  testWidgets('opens with a greeting and a text box, no prepared questions', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('TAP Buddy'), findsOneWidget);
    expect(find.text('Hello Aarav!\nHow may I help you?'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('click the button'), findsNothing);
  });

  testWidgets('a typed question is sent with the language and the step', (
    tester,
  ) async {
    final repo = await _pump(tester, fromActivity: true);
    await tester.enterText(find.byType(TextField), 'Photo kaise bhejte hain?');
    await tester.tap(find.byType(IconButton).last);
    await tester.pump();
    await tester.pump();
    expect(repo.asked.single.$1, 'Photo kaise bhejte hain?');
    expect(repo.asked.single.$2, {
      'screen': 'activity',
      'language': 'hi',
      'step': 'make',
    });
    expect(find.text('Photo kaise bhejte hain?'), findsOneWidget);
    expect(find.text('Tap Add my work.'), findsOneWidget);
    expect(find.text('Back to activity'), findsOneWidget);
  });

  testWidgets('opened from Home: no "Back to activity"', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'What is a sprite?');
    await tester.tap(find.byType(IconButton).last);
    await tester.pump();
    await tester.pump();
    expect(find.text('Back to activity'), findsNothing);
  });

  testWidgets('desktop only: an emoji button adds to the message', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byTooltip('Emoji'), findsNothing);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hi ');
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('👍'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Hi 👍',
    );
  });

  testWidgets('the answers can be selected and copied', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tapBuddyRepositoryProvider.overrideWithValue(_FakeRepo()),
          studentLanguageProvider.overrideWithValue('en'),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAskTapSheet(
                  context,
                  studentName: 'Aarav',
                  screen: 'home',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      find.ancestor(
        of: find.text('Hello Aarav!\nHow may I help you?'),
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );
  });

  group(
    'the composer follows the Figma "Dual-Input Bar" (product bug #61)',
    () {
      testWidgets('a grey pill field, Body Large text, no border', (
        tester,
      ) async {
        await _pump(tester);
        final field = tester.widget<TextField>(find.byType(TextField));
        final d = field.decoration!;
        expect(d.fillColor, const Color(0xFFEEEEF1)); // bg-surface-alt
        final border = d.border! as OutlineInputBorder;
        expect(border.borderRadius, BorderRadius.circular(9999));
        expect(border.borderSide, BorderSide.none);
        expect(d.hintStyle!.fontSize, 16);
        expect(d.hintStyle!.color, const Color(0xFF6E6E7A)); // text-secondary
        expect(field.style!.fontSize, 16);
        expect(field.style!.height, 24 / 16);
      });

      testWidgets(
        'the send button is 48 round, purple, and the arrow points right',
        (tester) async {
          await _pump(tester);
          final button = find.byType(IconButton).last;
          expect(tester.getSize(button), const Size(48, 48));
          final icon = tester.widget<AppIcon>(
            find.descendant(of: button, matching: find.byType(AppIcon)),
          );
          expect(icon.asset, AppIcons.arrowRight);
          expect(icon.color, Colors.white);
        },
      );

      testWidgets('the sheet closes with the Figma close icon', (tester) async {
        await _pump(tester);
        expect(
          tester
              .widgetList<AppIcon>(find.byType(AppIcon))
              .any((i) => i.asset == AppIcons.close),
          isTrue,
        );
      });

      test('the sheet uses no Material icons', () {
        final text = File(
          'lib/shared/ask_tap/ask_tap_sheet.dart',
        ).readAsStringSync();
        expect(RegExp(r'(?<![A-Za-z])Icons\.').hasMatch(text), isFalse);
      });
    },
  );

  testWidgets('desktop: a 440 panel on the right, the page dimmed (S-06)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tapBuddyRepositoryProvider.overrideWithValue(_FakeRepo()),
          studentLanguageProvider.overrideWithValue('en'),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAskTapSheet(
                context,
                studentName: 'Aarav Kumar',
                screen: 'home',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byType(AskTapSheet));
    expect(panel.width, 440);
    expect(panel.right, 1440);
    expect(panel.height, 900);
    final barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(barrier.color, const Color(0x80000000));
  });
}
