import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_results_cards.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_submitted_preview.dart';
import 'package:tapapp/features/classroom/presentation/widgets/friends_made_row.dart';
import 'package:tapapp/features/classroom/presentation/widgets/submission_confirm_dialog.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/widgets/dashed_upload_box.dart';

/// Figma desktop (1440): send work S-01 2189:11380, S-03 2189:11415, results
/// C19 2189:11691, C27 2189:11744.
Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1440, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 856, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// The text style of the one [Text] that shows [text]: size, line height, weight.
void _font(
  WidgetTester t,
  String text,
  double size,
  double line,
  FontWeight weight,
) {
  final style = t.widget<Text>(find.text(text)).style!;
  expect(style.fontSize, size, reason: '$text size');
  expect(
    style.height! * style.fontSize!,
    closeTo(line, 0.01),
    reason: '$text line',
  );
  expect(style.fontWeight, weight, reason: '$text weight');
}

void main() {
  testWidgets('friends tiles are 120 x 96 with 12 between (S-01)', (t) async {
    await _pump(t, FriendsMadeRow(wide: true, onOpen: (_) {}));
    expect(
      t.getSize(find.byKey(const ValueKey('friend-tile-0'))),
      const Size(120, 96),
    );
    expect(
      t.getTopLeft(find.byKey(const ValueKey('friend-tile-1'))).dx -
          t.getTopRight(find.byKey(const ValueKey('friend-tile-0'))).dx,
      12,
    );
  });

  testWidgets('drop zone: 32 at the sides, 24 above and below (S-01)', (
    t,
  ) async {
    await _pump(
      t,
      const DashedUploadBox(wide: true, child: SizedBox(height: 10, width: 10)),
    );
    final size = t.getSize(find.byType(DashedUploadBox));
    expect(size.height, 10 + 48);
    expect(size.width, 856);
  });

  testWidgets('photo bubble: 440 wide at the right (C19)', (t) async {
    await _pump(t, ClassSubmittedPreview(bytes: Uint8List(0), isVideo: true));
    final box = find.byKey(const ValueKey('photo-bubble'));
    expect(t.getSize(box).width, 440);
    expect(t.getTopRight(box).dx, 856);
  });

  testWidgets('sending bubble is 312 wide (S-04)', (t) async {
    await _pump(
      t,
      ClassSubmittedPreview(
        bytes: null,
        isVideo: false,
        progress: ValueNotifier<double?>(0.6),
      ),
    );
    expect(t.getSize(find.byKey(const ValueKey('photo-bubble'))).width, 312);
    expect(find.textContaining('60'), findsOneWidget);
  });

  testWidgets('YOU WON bubble: 440 wide, inner card 455 high (C27)', (t) async {
    await _pump(
      t,
      ClassYouWonCard(
        image: 'none.png',
        label: 'Activity Points',
        points: 50,
        buttonLabel: 'Continue',
        onContinue: () {},
      ),
    );
    final bubble = find.byKey(const ValueKey('you-won-bubble'));
    expect(t.getSize(bubble).width, 440);
    // 12 + 455 + 4 + 24 + 4 + 32 (inner card, row with the pill, bottom).
    expect(t.getSize(bubble).height, greaterThan(455 + 12 + 32));
  });

  testWidgets('choice buttons: 360 wide at the left (C26)', (t) async {
    await _pump(
      t,
      ClassChoiceButtons(primaryLabel: 'Yes Yes Yes', onPrimary: () {}),
    );
    final button = find.text('Yes Yes Yes');
    expect(t.getTopLeft(button).dx, greaterThanOrEqualTo(0));
    expect(t.getSize(find.byType(ElevatedButton)), const Size(360, 80));
  });

  testWidgets('confirm dialog: 360 high preview, 80 high buttons (S-03)', (
    t,
  ) async {
    await _pump(
      t,
      SizedBox(
        width: 720,
        child: SubmissionConfirmDialog(
          wide: true,
          title: 'Get ready for ScratchJr',
          bytes: null,
          isVideo: false,
          onSend: () {},
          onChange: () {},
          onClose: () {},
        ),
      ),
    );
    expect(t.getSize(find.byKey(const ValueKey('preview-box'))).height, 360);
    expect(
      t.getSize(find.byKey(const ValueKey('preview-close'))),
      const Size(44, 44),
    );
    expect(t.getSize(find.byType(ElevatedButton)).height, 80);
    expect(t.getSize(find.byType(FilledButton)).height, 80);
  });

  testWidgets('desktop fonts: friends label 14/20, preview dialog (S-03)', (
    t,
  ) async {
    await _pump(t, FriendsMadeRow(wide: true, onOpen: (_) {}));
    _font(t, 'See what your friends made 👀', 14, 20, FontWeight.w400);
    await _pump(
      t,
      SizedBox(
        width: 720,
        child: SubmissionConfirmDialog(
          wide: true,
          title: 'Get ready for ScratchJr',
          bytes: null,
          isVideo: false,
          onSend: () {},
          onChange: () {},
          onClose: () {},
        ),
      ),
    );
    _font(t, 'GET READY FOR SCRATCHJR', 14, 20, FontWeight.w500);
    _font(t, 'Check your work before sending', 22, 32, FontWeight.w600);
    _font(t, 'Photo · right kind for this activity', 14, 20, FontWeight.w500);
    _font(t, 'Send to TAP Buddy', 18, 24, FontWeight.w500);
    _font(t, 'Change file', 18, 24, FontWeight.w500);
  });

  testWidgets('phone fonts: the preview screen (M-S-03, 2189:13411)', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 812);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SubmissionConfirmDialog(
            title: 'Get ready for ScratchJr',
            bytes: null,
            isVideo: false,
            onSend: () {},
            onChange: () {},
            onClose: () {},
          ),
        ),
      ),
    );
    await t.pump();
    _font(t, 'GET READY FOR SCRATCHJR', 12, 16, FontWeight.w500);
    _font(t, 'Check your work before sending', 18, 24, FontWeight.w600);
    _font(t, 'Photo · right kind for this activity', 14, 20, FontWeight.w500);
    _font(t, 'Send to TAP Buddy', 18, 24, FontWeight.w600);
    _font(t, 'Change file', 16, 24, FontWeight.w500);
    // Figma: the tag has 10 on the left and 14 on the right.
    expect(t.getSize(find.byKey(const ValueKey('format-tag'))).height, 32);
  });

  testWidgets('desktop fonts: YOU WON row (C27)', (t) async {
    await _pump(
      t,
      ClassYouWonCard(
        image: 'none.png',
        label: 'Activity Points',
        points: 50,
        buttonLabel: 'Continue',
        onContinue: () {},
      ),
    );
    _font(t, 'Activity Points', 18, 24, FontWeight.w500);
    _font(t, '50', 14, 20, FontWeight.w500);
  });
}
