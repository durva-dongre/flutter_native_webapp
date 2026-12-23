import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/learning_progress/resend_on_open.dart';
import 'package:tapapp/features/classroom/presentation/class_screen.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_results_cards.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_submission_card.dart';
import 'package:tapapp/features/classroom/presentation/widgets/submission_confirm_dialog.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/web/file_drop.dart';

import 'support/chat_harness.dart';

/// Figma S-01 and S-02 (desktop): "Drag your work here" above the button, and a
/// file dragged over the page turns the box into "Drop it here" and highlights
/// the chat column.
void main() {
  testWidgets('after rejected work: one upload box that takes a drop', (
    tester,
  ) async {
    late void Function(bool) over;
    ClassSubmissionCard.dropListener = ({required onOver, required onDrop}) {
      over = onOver;
      return () {};
    };
    addTearDown(() => ClassSubmissionCard.dropListener = listenForFileDrop);

    final h = (await tester.runAsync(() => ChatHarness.start(notValid: true)))!;
    addTearDown(() => tester.runAsync(h.close));
    await tester.runAsync(() => h.until(() => h.has('NOT-VALID')));
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [resendOnOpenProvider.overrideWith((ref) => false)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ClassChatView(controller: h.controller)),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    // The connection-error picture is loaded while there is still internet.
    expect(
      PaintingBinding.instance.imageCache
          .statusForKey(
            AssetBundleImageKey(
              bundle: rootBundle,
              name: ClassOfflineCard.art,
              scale: 1,
            ),
          )
          .tracked,
      isTrue,
    );
    expect(find.textContaining('Add your work'), findsOneWidget);
    expect(find.text('Drag your work here'), findsOneWidget);
    expect(find.textContaining('Need help'), findsNothing);
    expect(find.textContaining('do it later'), findsOneWidget);
    over(true);
    await tester.pump();
    expect(find.textContaining('Drop it here'), findsOneWidget);
    over(false);
  });

  testWidgets('drag over, then drop a wrong file', (tester) async {
    late void Function(bool) over;
    late void Function(DroppedFile) drop;
    ClassSubmissionCard.dropListener = ({required onOver, required onDrop}) {
      over = onOver;
      drop = onDrop;
      return () {};
    };
    addTearDown(() => ClassSubmissionCard.dropListener = listenForFileDrop);

    final h = (await tester.runAsync(
      () => ChatHarness.start(notValid: true, startWithSendAgain: true),
    ))!;
    addTearDown(() => tester.runAsync(h.close));
    await tester.runAsync(() => h.until(() => h.has('AF-007')));
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [resendOnOpenProvider.overrideWith((ref) => false)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ClassChatView(controller: h.controller)),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 4));

    expect(find.text('Drag your work here'), findsOneWidget);
    expect(find.text('or'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-drop-highlight')), findsNothing);

    over(true);
    await tester.pump();
    expect(find.textContaining('Drop it here'), findsOneWidget);
    expect(find.text('Drag your work here'), findsNothing);
    expect(find.byKey(const ValueKey('chat-drop-highlight')), findsOneWidget);
    expect(h.controller.fileDragOver.value, isTrue);

    over(false);
    await tester.pump();
    expect(find.textContaining('Drop it here'), findsNothing);
    expect(h.controller.fileDragOver.value, isFalse);

    drop((name: 'notes.txt', mimeType: 'text/plain', url: 'blob:none'));
    await tester.pump();
    expect(find.textContaining('This is not a photo'), findsOneWidget);

    // A photo: the same preview dialog as a file from the chooser.
    final png = File('${Directory.systemTemp.path}/tap_drop_test.png')
      ..writeAsBytesSync(Uint8List.fromList(_tinyPng));
    addTearDown(png.deleteSync);
    await tester.runAsync(() async {
      drop((name: 'work.png', mimeType: 'image/png', url: png.path));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SubmissionConfirmDialog), findsOneWidget);

    // Drop the screen, then let its timers run out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}

/// A 1 x 1 PNG.
const _tinyPng = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xFF, 0xFF, 0x3F,
  0x00, 0x05, 0xFE, 0x02, 0xFE, 0xA7, 0x35, 0x81, 0x84, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];
