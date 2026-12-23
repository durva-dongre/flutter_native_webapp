import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_section_checkpoint.dart';
import 'package:tapapp/features/classroom/presentation/widgets/class_video_reward_card.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/shared/audio/clip_audio.dart';
import 'package:tapapp/shared/widgets/speaker_button.dart';

/// Figma C05 (video reward) and C25 (Pro tip): the card shows the speaker icon.
void main() {
  Future<void> pump(WidgetTester tester, Widget card) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioIndexProvider.overrideWith(
            (ref) async => {
              'chatProTip': {
                'en': {'hash': 'h'},
              },
            },
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: card)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the video reward text has a speaker icon', (tester) async {
    await pump(
      tester,
      const ClassVideoRewardCard(text: 'You earned 10 points'),
    );
    expect(find.byType(SpeakerButton), findsOneWidget);
  });

  testWidgets('the Pro tip checkpoint has a speaker icon', (tester) async {
    await pump(
      tester,
      ClassSectionCheckpoint(
        kind: ClassSectionCheckpointKind.submission,
        text: 'Pro tip',
        buttonLabel: 'Send again',
        onPressed: () {},
        audioKey: 'chatProTip',
      ),
    );
    expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
  });
}
