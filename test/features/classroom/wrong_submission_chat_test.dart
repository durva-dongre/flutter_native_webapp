import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/progress/progress_models.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';

import 'support/chat_harness.dart';

/// Product team (8 Dec, issue 11): a work that is not valid gets the Figma
/// "M-C25A · Feedback — wrong submission": the "Wrong submission!" picture, then
/// TAP Buddy's message in the pink bubble. No pro tip.
final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  test('the Figma text, with the points of the config', () {
    expect(
      _en.chatWrongSubmission('Asha', 10),
      '*Oh no Asha!!!*💔\n'
      'This isn’t the right kind of work for this activity 🥺\n\n'
      'You’ll get 10 points only when you send your work as a photo or video 📷\n\n'
      'I know you’ll do better next time 💪',
    );
  });

  test('the points are not known: the same words, no number', () {
    expect(
      _en.chatWrongSubmissionNoPoints('Asha'),
      contains('You’ll get points only when you send'),
    );
  });

  test(
    'the chat shows the picture, then the message, then the upload',
    () async {
      final h = await ChatHarness.start(
        notValid: true,
        rules: const PointRules(reviewValid: 10),
      );
      addTearDown(h.close);
      await h.until(() => h.has('NOT-VALID'));
      final ids = h.thread.map((m) => m.stepId).toList();
      final art = h.thread.firstWhere((m) => m.stepId == 'NOT-VALID-ART');
      expect(art.data['image'], 'assets/class-screen/wrong-submission.webp');
      expect(art.data['action'], 'wrong_submission_art');
      final said = h.thread.where(
        (m) => (m.text ?? '').startsWith('*Oh no Asha'),
      );
      expect(said, hasLength(1));
      expect(said.single.text, contains('You’ll get 10 points only when'));
      expect(
        h.thread.any((m) => (m.text ?? '').contains('Pro tip')),
        isFalse,
        reason: 'the pro tip is in M-C25, not in M-C25A',
      );
      expect(ids.indexOf('NOT-VALID-ART') < ids.indexOf('NOT-VALID'), isTrue);
    },
  );
}
