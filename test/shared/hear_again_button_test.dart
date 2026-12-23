import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_section_checkpoint.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/audio/clip_audio.dart';
import 'package:tapapp/shared/widgets/hear_again_button.dart';

/// Figma C01 and M-C01: "Play audio" first, "Hear again" after the first tap.
void main() {
  Future<List<String>> pump(WidgetTester tester, String locale) async {
    final asked = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          speechUrlProvider.overrideWithValue((text, lang) async {
            asked.add('$lang|$text');
            return 'blob:x';
          }),
          clipEngineProvider.overrideWithValue((path, onEnded) => () {}),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: HearAgainButton(speak: 'Today we will build! 🎉'),
          ),
        ),
      ),
    );
    return asked;
  }

  testWidgets(
    'the label changes after the first tap, and the Worker reads it',
    (tester) async {
      final asked = await pump(tester, 'en');
      expect(find.text('Play audio'), findsOneWidget);
      await tester.tap(find.byType(HearAgainButton));
      await tester.pump();
      expect(find.text('Hear again'), findsOneWidget);
      expect(asked, ['en-IN|Today we will build!']);
    },
  );

  testWidgets('no voice for other languages: no button', (tester) async {
    await pump(tester, 'kn');
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('TAP Buddy says Speaking and pulses only while the voice plays', (
    tester,
  ) async {
    late void Function() ended;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          speechUrlProvider.overrideWithValue((text, lang) async => 'blob:x'),
          clipEngineProvider.overrideWithValue((path, onEnded) {
            ended = onEnded;
            return () {};
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ClassSectionCheckpoint(
                kind: ClassSectionCheckpointKind.video,
                text: 'Today we will build!',
                buttonLabel: 'Watch',
                onPressed: () {},
                hearAgain: true,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Speaking'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.tap(find.byType(HearAgainButton));
    await tester.pump();
    await tester.pump();
    expect(find.text('Speaking'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);

    ended(); // the clip ends
    await tester.pump();
    expect(find.text('Speaking'), findsNothing);
    await tester.pumpAndSettle(); // times out if the pulse never stops
  });
}
