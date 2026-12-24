// Target path in repo: lib/domain/auth_school/school_language_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';

/// The language the student has picked on [SchoolLanguageScreen] (SL-10)
/// but has not yet signed in with -- there is no `ActiveProfileModel` yet
/// for `studentLanguageProvider` to read, so the school flow needs its own
/// holder for "what to render in right now" between that pick and the
/// moment sign-in actually finishes.
///
/// Defaults to [AppConstants.defaultLanguageCode] (English), matching
/// `SchoolLanguageScreen`'s own default pill selection. Only
/// `SchoolLanguageScreen` writes to this; every other school screen between
/// SL-10 and a finished sign-in only reads it, through `schoolL10n` in
/// `l10n.dart` (or by watching this provider directly and calling
/// `lookupAppLocalizations`).
///
/// Once `finishSchoolLogin` completes, the real profile exists and
/// `studentLanguageProvider` takes over for the rest of the app -- nothing
/// here is read again until the next school sign-in resets it (see
/// `SchoolEntryScreen`, which resets this alongside `schoolLoginFlowProvider`
/// whenever a fresh code entry starts).
final schoolPickedLanguageProvider =
    StateProvider<String>((ref) => AppConstants.defaultLanguageCode);