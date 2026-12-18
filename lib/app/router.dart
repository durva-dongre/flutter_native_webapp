import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/error/presentation/error_screen.dart';
import '../features/auth/presentation/open_link_screen.dart';
import '../features/auth/presentation/link_sign_in_screen.dart';
import '../features/auth/presentation/profile_select_screen.dart';
import '../features/auth_school/presentation/school_navigation.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/classroom/presentation/class_screen.dart';
import '../features/gallery/presentation/gallery_screen.dart';
import '../features/me/presentation/me_screen.dart';
import '../features/settings/presentation/edit_profile_screen.dart';
import '../features/welcome/presentation/welcome_screen.dart';
import '../core/cache/local_cache_provider.dart';
import '../domain/profile/profile_provider.dart';
import '../domain/welcome/welcome_seen.dart';
import '../core/router/app_routes.dart';
import '../core/theme/app_breakpoints.dart';
import '../core/router/link_entry.dart';

class _AuthRefreshListenable extends ChangeNotifier {
  _AuthRefreshListenable(this._ref) {
    _sub = _ref.listen<AsyncValue<dynamic>>(activeProfileProvider, (
      previous,
      next,
    ) {
      if (next.hasValue || next.hasError) {
        hasResolvedOnce = true;
      }
      notifyListeners();
    }, fireImmediately: false);

    final current = _ref.read(activeProfileProvider);
    if (current.hasValue || current.hasError) {
      hasResolvedOnce = true;
    }
  }

  final Ref _ref;
  late final ProviderSubscription<AsyncValue<dynamic>> _sub;

  bool hasResolvedOnce = false;

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

const Set<String> _authOnlyRoutes = {
  AppRoutes.splash,
  AppRoutes.openLink,
  AppRoutes.profileSelect,
};

const Set<String> _publicRoutes = {
  AppRoutes.splash,
  AppRoutes.openLink,
  AppRoutes.profileSelect,
  AppRoutes.error,
};

final _welcomeGateProvider = StateProvider<bool>((ref) => false);

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _AuthRefreshListenable(ref);
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    initialLocation: initialLocationFor(Uri.base) ?? AppRoutes.splash,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final activeProfileAsync = ref.read(activeProfileProvider);
      final target = state.matchedLocation;

      // The magic link opens on its own: it signs the student in itself.
      if (target.startsWith('/l/')) return null;

      // The school sign-in is its own self-contained flow, like the magic
      // link: it is never redirected away mid-step, whatever the login state.
      if (target == AppRoutes.school ||
          target.startsWith('${AppRoutes.school}/')) {
        return null;
      }

      if (activeProfileAsync.isLoading &&
          !activeProfileAsync.hasValue &&
          !refreshListenable.hasResolvedOnce) {
        return target == AppRoutes.splash ? null : AppRoutes.splash;
      }

      if (activeProfileAsync.isLoading && !activeProfileAsync.hasValue) {
        return null;
      }

      if (activeProfileAsync.hasError) {
        return _publicRoutes.contains(target) && target != AppRoutes.splash
            ? null
            : AppRoutes.openLink;
      }

      final profile = activeProfileAsync.value;
      final loggedIn = profile != null;

      if (!loggedIn) {
        if (target != AppRoutes.splash && _publicRoutes.contains(target)) {
          return null;
        }
        return AppRoutes.openLink;
      }

      // Once for each student on the phone (issue 12): the gate is also open when
      // the saved flag says this student saw it before.
      final cache = ref.read(localCacheProvider).valueOrNull;
      final welcomeShown =
          ref.read(_welcomeGateProvider) ||
          (cache != null && welcomeSeen(cache, profile.learnerId));
      if (!welcomeShown) {
        if (target == AppRoutes.welcome) return null;
        if (_authOnlyRoutes.contains(target) || target == AppRoutes.home) {
          return AppRoutes.welcome;
        }
        return null;
      }

      if (_authOnlyRoutes.contains(target) || target == AppRoutes.welcome) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        // Blank on purpose: only shown while the saved student loads.
        pageBuilder: (context, state) => AppRoutes.page(
          state,
          const Scaffold(backgroundColor: Colors.white),
        ),
      ),
      GoRoute(
        path: AppRoutes.openLink,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const OpenLinkScreen()),
      ),
      GoRoute(
        path: AppRoutes.profileSelect,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const ProfileSelectScreen()),
      ),
      GoRoute(
        path: AppRoutes.link,
        pageBuilder: (context, state) => AppRoutes.page(
          state,
          LinkSignInScreen(
            code: state.pathParameters['code'] ?? '',
            studentId: state.uri.queryParameters['st_id'],
          ),
        ),
      ),
      // BUG FIX: schoolRoute (the whole /school/* tree -- welcome, class,
      // search, confirm, no-match) was defined in school_navigation.dart but
      // never actually added to this routes list, so go_router had no route
      // registered for any /school/* path at all. Hitting /school/welcome
      // (or any step) showed a blank page with no "no routes for location"
      // banner because the redirect above explicitly lets every /school/*
      // target fall through with `return null` before go_router ever gets a
      // chance to say the route doesn't exist -- it just renders nothing.
      schoolRoute,
      GoRoute(
        path: AppRoutes.welcome,
        pageBuilder: (context, state) => AppRoutes.page(
          state,
          WelcomeBackScreen(
            onDone: () {
              ref.read(_welcomeGateProvider.notifier).state = true;
              final cache = ref.read(localCacheProvider).valueOrNull;
              final id = ref.read(activeProfileProvider).valueOrNull?.learnerId;
              if (cache != null && id != null) {
                unawaited(markWelcomeSeen(cache, id));
              }
            },
          ),
        ),
      ),

      GoRoute(
        path: AppRoutes.home,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const HomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.classroom,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const ClassScreen()),
      ),
      GoRoute(
        path: AppRoutes.gallery,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const GalleryScreen()),
      ),
      GoRoute(
        path: AppRoutes.me,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const MeScreen()),
      ),
      GoRoute(
        path: AppRoutes.profile,
        pageBuilder: (context, state) => AppRoutes.page(
          state,
          // Desktop (Figma ME-03): the form is the profile card on Me.
          AppBreakpoints.isWide(context)
              ? const MeScreen(editor: EditProfileScreen(wide: true))
              : const EditProfileScreen(),
        ),
      ),
      GoRoute(
        path: AppRoutes.error,
        pageBuilder: (context, state) =>
            AppRoutes.page(state, const ErrorScreen()),
      ),
    ],
  );
});