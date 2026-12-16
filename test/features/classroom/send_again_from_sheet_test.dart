import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/learning_progress/resend_on_open.dart';
import 'package:tapapp/features/classroom/presentation/class_screen.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import 'support/chat_harness.dart';

/// Product team (16 Dec): "Send again" in the "Wrong submission" sheet on the
/// Journey goes to the "Add your work" page, not to Home. It does what "Add my
/// work" does in the wrong-submission chat: a new attempt and the work card. The
/// picker does not open by itself, so the student sees the page first.
void main() {
  test('from the sheet: straight to the Add your work card', () async {
    final h = await ChatHarness.start(notValid: true, startWithSendAgain: true);
    addTearDown(h.close);
    await h.until(() => h.has('AF-007'));
    expect(
      h.has('NOT-VALID'),
      isFalse,
      reason: 'no second wrong-submission chat',
    );
    final card = h.thread.firstWhere((m) => m.stepId == 'AF-007');
    expect(
      card.data['autoPick'],
      isFalse,
      reason: 'the page first, then a tap',
    );
  });

  test('opened any other way: the wrong-submission chat, as before', () async {
    final h = await ChatHarness.start(notValid: true);
    addTearDown(h.close);
    await h.until(() => h.has('NOT-VALID'));
    expect(h.has('AF-007'), isFalse);
  });

  test(
    'the flag does nothing when the work is not a wrong submission',
    () async {
      final h = await ChatHarness.start(
        waiting: true,
        startWithSendAgain: true,
      );
      addTearDown(h.close);
      await h.until(() => h.has('WAITING'));
      expect(h.has('AF-007'), isFalse);
    },
  );

  testWidgets('the screen uses the flag once: it is cleared when shown', (
    tester,
  ) async {
    final h = (await tester.runAsync(
      () => ChatHarness.start(notValid: true, startWithSendAgain: true),
    ))!;
    addTearDown(() => tester.runAsync(h.close));
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [resendOnOpenProvider.overrideWith((ref) => true)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ClassChatView(
              controller: h.controller,
              onStartNextActivity: () {},
            ),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ClassChatView)),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(container.read(resendOnOpenProvider), isFalse);
  });
}
