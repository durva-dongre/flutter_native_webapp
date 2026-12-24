import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../domain/profile/profile_provider.dart';
import '../../../shared/web/address_bar.dart';
import 'school_class_code_screen.dart';
import 'school_confirm_screen.dart';
import 'school_entry_screen.dart';
import 'school_language_screen.dart';
import 'school_name_search_screen.dart';
import 'school_no_match_screen.dart';

/// Finishes a school sign-in the same way `LinkSignInScreen` finishes a
/// magic-link one: the active profile is refreshed and the student is sent to
/// Home.
///
/// Navigates FIRST, and only resets `schoolLoginFlowProvider` on the next
/// frame, after `context.go` has already left the school screens. Resetting
/// it first (as an earlier version of this function did) clears
/// `selectedClass`, which `SchoolFlowGuard` on the still-mounted confirm
/// screen reads on its very next rebuild; when the guard's own
/// `postFrameCallback` landed after `context.go(AppRoutes.home)`, it fired
/// `context.go(AppRoutes.school)` last and the student bounced straight back
/// to the school code screen instead of reaching Home (or Welcome, for a
/// first-time student). Navigating before the reset avoids that race: by the
/// time the flow state is cleared, go_router has already moved on and the
/// school screens -- and their guards -- are no longer in the tree.
void finishSchoolLogin(BuildContext context, WidgetRef ref) {
  ref.invalidate(activeProfileProvider);
  clearPathFromAddressBar();
  context.go(AppRoutes.home);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    ref.read(schoolLoginFlowProvider.notifier).reset();
  });
}

/// The school sign-in, one route tree, apart from `/l/<code>`. Add this one
/// route to the `routes:` list of the app's `GoRouter`. The screens are pushed,
/// so Back goes to the step before.
///
/// v5: `AppRoutes.schoolClassSelect` (`/school/class`) now serves the class
/// *code* screen ([SchoolClassCodeScreen]) rather than a class-list grid --
/// same route constant, new screen and semantics, kept as-is so nothing else
/// that links to this step needs to change. The old self-registration route
/// constant has been removed entirely (no server endpoint is left to
/// register a new student); `AppRoutes.schoolNoMatch` replaces it as the
/// terminal "ask your teacher" state.
///
/// SL-10: `AppRoutes.schoolWelcome` (`/school/welcome`) is new --
/// "Namaste! I'm TAP Buddy", the language picker. [AppRoutes.school] ITSELF
/// still renders [SchoolEntryScreen] (the code screen) exactly as before --
/// a device with no saved school session has nothing to restore, so the
/// code screen is still the first thing it sees. Both a fresh code resolve
/// and a restored session now land on [AppRoutes.schoolWelcome] before the
/// class code step (see `SchoolEntryScreen`'s own doc comment). The screen
/// itself (`SchoolLanguageScreen`) reads the real resolved school name
/// straight from `schoolLoginFlowProvider`'s `schoolInfo`, so nothing needs
/// to be passed to it here any more -- it used to be handed the raw
/// `school_id` query param as if it were the display name, which showed
/// the code instead of the school's actual name on screen.
///
/// BUG FIX (tickets 3 & 4, and the "always bounces back to Welcome"
/// navigation bug): [AppRoutes.school]'s `pageBuilder` now also reads a
/// `fresh` query parameter (`/school?fresh=1`) and passes it through to
/// [SchoolEntryScreen.forceFresh]. Every "not my school" / "wrong school,
/// use a different code" link in the flow (on the entry screen itself, the
/// language screen, and the class-code screen) now navigates here with
/// that parameter set via [schoolEntryFreshUri], instead of plain
/// `context.go(AppRoutes.school)` -- which, on a device with a saved
/// session, used to immediately auto-restore and bounce straight back to
/// `/school/welcome` before the student could type anything, making
/// "wrong school" unreachable in practice.
///
/// BUG FIX (compile error): this route tree previously imported
/// `SchoolNameSearchScreen` from both `school_class_code_screen.dart` and
/// `school_name_search_screen.dart` -- a leftover from a copy/paste where
/// the class-code screen's file briefly held a duplicate of the name-search
/// screen's source. `school_class_code_screen.dart` now holds only
/// [SchoolClassCodeScreen] (step 2, the class code), and
/// `school_name_search_screen.dart` holds only `SchoolNameSearchScreen`
/// (step 3, "Find your name") -- each route below imports the screen it
/// actually needs from its own real file, with nothing duplicated.
final GoRoute schoolRoute = GoRoute(
  path: AppRoutes.school,
  pageBuilder: (context, state) => AppRoutes.page(
    state,
    SchoolEntryScreen(
      schoolId: state.uri.queryParameters['school_id'],
      forceFresh: state.uri.queryParameters['fresh'] == '1',
    ),
  ),
  routes: [
    GoRoute(
      path: 'welcome',
      pageBuilder: (context, state) =>
          AppRoutes.page(state, const SchoolLanguageScreen()),
    ),
    GoRoute(
      path: 'class',
      pageBuilder: (context, state) =>
          AppRoutes.page(state, const SchoolClassCodeScreen()),
    ),
    GoRoute(
      path: 'search',
      pageBuilder: (context, state) =>
          AppRoutes.page(state, const SchoolNameSearchScreen()),
    ),
    GoRoute(
      path: 'confirm',
      pageBuilder: (context, state) =>
          AppRoutes.page(state, const SchoolConfirmScreen()),
    ),
    GoRoute(
      path: 'no-match',
      pageBuilder: (context, state) =>
          AppRoutes.page(state, const SchoolNoMatchScreen()),
    ),
  ],
);

/// The URI every "not my school" / "wrong school" link in the flow should
/// navigate to: `/school?fresh=1`, which [schoolRoute] reads to force
/// [SchoolEntryScreen] to show its editable code form immediately, skipping
/// the saved-session restore that would otherwise bounce the student
/// straight back to `/school/welcome`. Callers should still forget the
/// saved session themselves first (via
/// `schoolLoginFlowProvider.notifier.forgetSchool()`) -- this URI only
/// controls what the destination screen does on arrival, it does not clear
/// any state itself.
String schoolEntryFreshUri() =>
    Uri(path: AppRoutes.school, queryParameters: {'fresh': '1'}).toString();