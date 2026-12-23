import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/audio/clip_audio.dart';
import 'package:tapapp/shared/widgets/speaker_button.dart';

void main() {
  final log = <String>[];
  final stops = <String, int>{};

  Future<void> pump(WidgetTester tester, {String locale = 'en'}) async {
    log.clear();
    stops.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioIndexProvider.overrideWith(
            (ref) async => {
              'a': {
                'en': {'hash': 'ha'},
                'hi': {'hash': 'hia'},
              },
              'b': {
                'en': {'hash': 'hb'},
              },
            },
          ),
          clipEngineProvider.overrideWithValue((path, onEnded) {
            log.add(path);
            return () => stops[path] = (stops[path] ?? 0) + 1;
          }),
        ],
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: Column(
              children: [
                SpeakerButton(audioKey: 'a'),
                SpeakerButton(audioKey: 'b'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'a second icon stops the first, the same icon stops and replays',
    (tester) async {
      await pump(tester);
      final icons = find.byType(SpeakerButton);
      await tester.tap(icons.at(0));
      await tester.pump();
      expect(log, ['assets/audio/en/ha.mp3']);

      await tester.tap(icons.at(1)); // another clip: the first stops
      await tester.pump();
      expect(stops['assets/audio/en/ha.mp3'], 1);
      expect(log.last, 'assets/audio/en/hb.mp3');

      await tester.tap(
        icons.at(1),
      ); // the same icon: it stops, nothing new starts
      await tester.pump();
      expect(stops['assets/audio/en/hb.mp3'], 1);
      expect(log.length, 2);

      await tester.tap(icons.at(1)); // and a tap after that plays it again
      await tester.pump();
      expect(log.length, 3);
    },
  );

  testWidgets('no clip in the app language: no icon (R-55)', (tester) async {
    await pump(tester, locale: 'hi');
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget); // "a" only
  });

  testWidgets('a dynamic bubble asks the Worker with the cleaned text', (
    tester,
  ) async {
    final asked = <String>[];
    final played = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioIndexProvider.overrideWith((ref) async => {}),
          speechUrlProvider.overrideWithValue((text, lang) async {
            asked.add('$lang|$text');
            return 'blob:x';
          }),
          clipEngineProvider.overrideWithValue((path, onEnded) {
            played.add(path);
            return () {};
          }),
        ],
        child: MaterialApp(
          locale: const Locale('hi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SpeakerButton(speak: 'अच्छा किया 🎉 *चैंप*'),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(SpeakerButton));
    await tester.pump();
    expect(asked, ['hi-IN|अच्छा किया चैंप।']);
    expect(played, ['blob:x']);
  });
}
