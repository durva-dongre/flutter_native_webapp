import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/presentation/class_screen.dart';
import 'package:tapapp/features/classroom/presentation/widgets/activity_step_bar.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_video_prompt.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import 'support/chat_harness.dart';

/// PM (watch.png, Figma M-C03): the first bubble is right under the step bar.
/// A short chat was centred in the screen, which left about 100 px of empty
/// space above it.
void main() {
  Future<ChatHarness> pump(WidgetTester tester, {Size? size}) async {
    final h = (await tester.runAsync(ChatHarness.start))!;
    addTearDown(() => tester.runAsync(h.close));
    h.controller.openVideo();
    tester.view.physicalSize = size ?? const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ClassChatView(controller: h.controller)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    // The "watch the full video" message comes after the typing dots.
    await tester.pump(const Duration(seconds: 2));
    return h;
  }

  for (final size in [const Size(375, 812), const Size(375, 1100)]) {
    testWidgets(
      'a short chat starts right under the step bar (${size.height})',
      (tester) async {
        await pump(tester, size: size);
        final bar = tester.getRect(find.byType(ActivityStepBar));
        final prompt = tester.getRect(find.byType(ClassVideoPrompt));
        // 20 of padding and 6 around the row, as in the Figma (about 12 to 16).
        expect(prompt.top - bar.bottom, lessThanOrEqualTo(26));
      },
    );
  }

  testWidgets('the chat area is as tall as the screen under the step bar', (
    tester,
  ) async {
    await pump(tester);
    final bar = tester.getRect(find.byType(ActivityStepBar));
    final scroll = tester.getRect(find.byType(SingleChildScrollView).first);
    expect(scroll.top, bar.bottom, reason: 'no gap above the chat');
    expect(scroll.bottom, 812, reason: 'it fills down to the bottom');
  });
}
