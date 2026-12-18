import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';

  /// Shown when there is no sign-in: "open the link TAP sent on WhatsApp".
  static const String openLink = '/open-link';
  static const String profileSelect = '/profile-select';
  static const String welcome = '/welcome';
  static const String home = '/home';
  static const String classroom = '/classroom';

  static const String me = '/me';
  static const String gallery = '/gallery';
  static const String profile = '/profile';
  static const String error = '/error';

  /// The magic link from WhatsApp carries a code: `/l/<code>`.
  static const String link = '/l/:code';
  static String linkFor(String code) => '/l/$code';

  /// Signing in through the school. Its own route tree, apart from `/l/<code>`.
  /// The steps are children of [school] (see `school_routes.dart`).
  static const String school = '/school';

  /// SL-10: "Namaste! I'm TAP Buddy", the language picker shown either right
  /// after a school code freshly resolves, or in place of the code screen
  /// entirely when this device already has a saved school session (see
  /// `SchoolEntryScreen._init`). A separate route from [school] itself:
  /// [school] keeps rendering the code-entry screen unchanged for a device
  /// with nothing saved yet.
  static const String schoolWelcome = '/school/welcome';
  /// v5: now the class-CODE step (`SchoolClassCodeScreen`), not a class-list
  /// grid -- same route constant kept as-is, screen and semantics changed.
  static const String schoolClassSelect = '/school/class';
  static const String schoolNameSearch = '/school/search';
  static const String schoolConfirm = '/school/confirm';
  /// v5: replaces the old self-registration route (that server endpoint no
  /// longer exists) -- the terminal "ask your teacher" state.
  static const String schoolNoMatch = '/school/no-match';

  /// A route's page. It needs its own key: without one, the Navigator treats
  /// the next page as the same page with new content, and a dialog or sheet
  /// opened above the old screen stays on top of the new one (the phone Back
  /// button left "Submission Help" over Home, and then a gray page).
  ///
  /// Every screen sits in a [SelectionArea]. Flutter draws text on a canvas, so
  /// the browser cannot select it. The area lets a student, a parent or a
  /// tester press and hold to select text and copy it, across several widgets.
  static Page<void> page(GoRouterState state, Widget child) =>
      NoTransitionPage<void>(
        key: state.pageKey,
        child: SelectionArea(child: child),
      );
}