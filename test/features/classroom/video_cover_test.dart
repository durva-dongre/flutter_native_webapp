import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_video_card.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import 'support/chat_harness.dart';

/// Product feedback (2026-12): like in WhatsApp, a tap on the video itself marks
/// it as watched. There is no "I watched" button.
void main() {
  testWidgets('a tap on the video cover marks it watched; no button', (
    tester,
  ) async {
    late ChatHarness h;
    await tester.runAsync(() async => h = await ChatHarness.start());
    h.controller.openVideo();
    final video = h.thread.firstWhere((m) => m.stepId == 'AF-004');

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ClassVideoCard(message: video, controller: h.controller),
            ),
          ),
        ),
      ),
    );
    // The cover shows the video's own picture from YouTube.
    expect(find.byKey(const Key('video-thumb')), findsOneWidget);
    // PM (watch3.png), Figma "Video Card/mobile": a WHITE card with a 1 px
    // #DEDEE3 line, radius 20, padding 16; only the box behind the video is grey.
    final card = tester.widget<Container>(
      find.byKey(const ValueKey('video-card')),
    );
    final d = card.decoration! as BoxDecoration;
    expect(d.color, Colors.white);
    expect(d.borderRadius, BorderRadius.circular(20));
    expect(d.border, Border.all(color: const Color(0xFFDEDEE3)));
    expect(card.padding, const EdgeInsets.all(16));
    // The title under the video is Figma's Body Large: 16, regular (M-C03).
    final title = tester.widget<Text>(find.text('Watch: Video')).style!;
    expect(title.fontWeight, FontWeight.w400);
    expect(title.fontSize, 16);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.textContaining('I watched'), findsNothing);

    await tester.tap(find.byKey(const Key('video-cover')));
    await tester.runAsync(
      () => h.until(() => h.recorder.calls.contains('video')),
    );
    expect(h.controller.videoWatched, isTrue);

    // Replacing the tree drops the card without building it again: a rebuild
    // would start the real player (a webview).
    await tester.pumpWidget(const SizedBox());
    // Only the controller: closing the Hive boxes inside a widget test hangs.
    h.controller.dispose();
  });
}
