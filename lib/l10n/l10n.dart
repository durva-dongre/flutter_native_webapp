// Target path in repo: lib/l10n/l10n.dart
//
// Combined on purpose: `context.l10n` (tied to whatever `Localizations` is
// active above the widget -- ultimately `studentLanguageProvider`, once a
// signed-in profile exists) and `ref.schoolL10n` (the school sign-in flow's
// own picked-but-not-yet-signed-in language preview, read from
// `schoolPickedLanguageProvider`) live in the same file since they're two
// small lookups built on the exact same `lookupAppLocalizations` function --
// no need for a second file.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auth_school/school_language_provider.dart';
import 'gen/app_localizations.dart';

export 'gen/app_localizations.dart';

/// `context.l10n.someText`: the app text in the student's language.
///
/// Falls back to English when no translations are installed above the widget
/// (some tests build a widget without the app). All app text is in
/// `lib/l10n/app_en.arb`. A language that lacks a text shows the English one.
extension AppL10n on BuildContext {
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      lookupAppLocalizations(const Locale('en'));
}

/// `ref.schoolL10n`: the app text in whatever language the student has
/// picked on `SchoolLanguageScreen` so far (see
/// `schoolPickedLanguageProvider`), independent of `context.l10n` /
/// `studentLanguageProvider` -- there is no signed-in profile yet for those
/// to read from during the rest of the school flow.
///
/// Every school screen reached after SL-10 and before a finished sign-in
/// (class code, name search, confirm, no-match, rate-limited) should read
/// its text through this instead of `context.l10n`, so a student who picked
/// Hindi on the Welcome screen keeps seeing Hindi all the way through
/// sign-in, not just on that one screen. `context.l10n` resumes being the
/// right thing to use the moment a profile exists (home, gallery, class,
/// me) -- nothing elsewhere in the app needs to change for that.
extension SchoolL10n on WidgetRef {
  AppLocalizations get schoolL10n =>
      lookupAppLocalizations(Locale(read(schoolPickedLanguageProvider)));
}

/// The same lookup for a plain [Ref] -- e.g. inside a provider or notifier
/// that wants strings for a one-off background action, where there is no
/// [WidgetRef] (and therefore no `ref.schoolL10n`) to call.
AppLocalizations schoolL10nFor(Ref ref) =>
    lookupAppLocalizations(Locale(ref.read(schoolPickedLanguageProvider)));