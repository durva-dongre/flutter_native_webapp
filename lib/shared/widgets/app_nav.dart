import '../../l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_breakpoints.dart';
import '../../core/theme/app_theme.dart';
import 'app_icon.dart';

class AppNav extends StatelessWidget {
  final Widget child;

  const AppNav({super.key, required this.child});

  /// The bottom bar has 3 items (R-1). There is no Class tab: the activity
  /// opens from Home (R-2), so Home stays the active tab while it runs.
  static final _items = [
    _NavDestination(
      AppRoutes.home,
      AppIcons.home,
      AppIcons.homeSolid,
      (l) => l.navHome,
    ),
    // The Figma Gallery icon is the skill passport (a card with a star).
    _NavDestination(
      AppRoutes.gallery,
      AppIcons.skillPassport,
      AppIcons.skillPassportSolid,
      (l) => l.navGallery,
    ),
    _NavDestination(
      AppRoutes.me,
      AppIcons.profile,
      AppIcons.profileSolid,
      (l) => l.navMe,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FA),
      body: child,
      bottomNavigationBar: _BottomNav(items: _items),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final List<_NavDestination> items;

  const _BottomNav({required this.items});

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;

    // Figma "Bottom Nav/desktop/v1": items 110 wide, 160 apart, 20 / 30 labels.
    if (AppBreakpoints.isWide(context)) {
      return Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 4),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.borderColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (i, item) in items.indexed) ...[
                  if (i > 0) const SizedBox(width: 160),
                  _WideNavItem(
                    item: item,
                    active: _isActive(item, location),
                    atRoute: location == item.route,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          height: 76,
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFE9E9F1))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final item in items)
                Flexible(
                  fit: FlexFit.loose,
                  child: SizedBox(
                    width: MediaQuery.sizeOf(context).width > 700 ? 180 : null,
                    child: _NavItem(
                      item: item,
                      active: _isActive(item, location),
                      atRoute: location == item.route,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The activity (`/classroom`) opens from Home, so it counts as Home.
/// Settings (`/profile`) is opened from Me, so it counts as Me.
bool _isActive(_NavDestination item, String location) =>
    location == item.route ||
    (item.route == AppRoutes.home && location == AppRoutes.classroom) ||
    (item.route == AppRoutes.me && location == AppRoutes.profile);

class _WideNavItem extends StatelessWidget {
  final _NavDestination item;
  final bool active;
  final bool atRoute;

  const _WideNavItem({
    required this.item,
    required this.active,
    required this.atRoute,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.white : AppTheme.subheadingColor;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: atRoute ? null : () => GoRouter.of(context).go(item.route),
      child: Container(
        width: 110,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppTheme.buttonColor : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: active ? AppTheme.buttonColor : AppTheme.subheadingColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: AppIcon(
                  active ? item.solidIcon : item.icon,
                  size: 24,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.label(context.l10n),
              style: GoogleFonts.inter(
                fontSize: 20,
                height: 30 / 20,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final _NavDestination item;
  final bool active;

  /// The student is exactly on this tab's page. A tab can be highlighted without
  /// that: on Settings, "Me" is highlighted but the Me page is not showing, so
  /// tapping it must go there.
  final bool atRoute;

  const _NavItem({
    required this.item,
    required this.active,
    required this.atRoute,
  });

  void _navigate(BuildContext context) {
    if (atRoute) return;
    final route = item.route;
    final router = GoRouter.of(context);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      router.go(route);
    });
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _navigate(context),
      child: Center(
        child: active
            ? Container(
                width: 80,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.buttonColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppIcon(item.solidIcon, size: 22, color: Colors.white),
                    const SizedBox(height: 2),
                    Text(
                      item.label(context.l10n),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF747583),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: AppIcon(item.icon, size: 20, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.label(context.l10n),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF7A7B8E),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _NavDestination {
  final String route;

  /// The Figma icon, outline (not selected) and solid (selected).
  final String icon;
  final String solidIcon;
  final String Function(AppLocalizations) label;

  const _NavDestination(this.route, this.icon, this.solidIcon, this.label);
}
