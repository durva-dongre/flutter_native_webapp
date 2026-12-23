import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/models/class_chat_message_model.dart';
import 'package:tapapp/features/classroom/presentation/class_screen.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import 'support/chat_harness.dart';

/// Desktop, connection error (Figma C23): the scrollbar is at the window edge,
/// not inside the 1200 box.
void main() {
  testWidgets('the error screen scrolls over the full width', (tester) async {
    final h = (await tester.runAsync(ChatHarness.start))!;
    addTearDown(() => tester.runAsync(h.close));
    // The video card first, so the error comes after it and stays last.
    await tester.runAsync(() async => h.controller.openVideo());
    await tester.runAsync(
      () => h.until(
        () =>
            !h.has('TYPING') &&
            h.thread.any((m) => m.contentType == ClassChatContentType.video),
      ),
    );
    h.recorder.failVideo = true;
    await tester.runAsync(h.controller.markVideoWatched);
    tester.view.physicalSize = const Size(1600, 600);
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
    await tester.pump(const Duration(seconds: 2));

    final box = find.byKey(const ValueKey('class-error-box'));
    expect(tester.getSize(box).width, 1200);
    final scroll = find.ancestor(of: box, matching: find.byType(Scrollable));
    expect(tester.getRect(scroll.first).right, 1600);
  });
}
