import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/app_theme.dart';

/// The icons of the Figma icon library (24px grid, 2px stroke, outline and solid),
/// exported as SVG into `assets/icons/`. Add one here when a screen needs it,
/// and use it with [AppIcon]. Use Material `Icons.*` only for an icon Figma does
/// not have.
class AppIcons {
  const AppIcons._();

  static const home = 'assets/icons/home.svg';
  static const homeSolid = 'assets/icons/home-solid.svg';
  static const skillPassport = 'assets/icons/skill-passport.svg';
  static const skillPassportSolid = 'assets/icons/skill-passport-solid.svg';
  static const profile = 'assets/icons/profile.svg';
  static const profileSolid = 'assets/icons/profile-solid.svg';
  static const arrowLeft = 'assets/icons/arrow-left.svg';
  static const info = 'assets/icons/info.svg';
  static const image = 'assets/icons/image.svg';
  static const lock = 'assets/icons/lock.svg';
  static const visualArts = 'assets/icons/visual-arts.svg';
  static const trophy = 'assets/icons/trophy.svg';
  static const check = 'assets/icons/check.svg';
  static const checkDouble = 'assets/icons/check-double.svg';
  static const arrowRight = 'assets/icons/arrow-right.svg';
  static const close = 'assets/icons/close.svg';
  static const warning = 'assets/icons/warning.svg';
  static const clock = 'assets/icons/clock.svg';
  static const settings = 'assets/icons/settings.svg';
  static const successSolid = 'assets/icons/success-solid.svg';
  static const book = 'assets/icons/book.svg';
  static const school = 'assets/icons/school.svg';
  static const science = 'assets/icons/science.svg';
  static const coding = 'assets/icons/coding.svg';
  static const edit = 'assets/icons/edit.svg';

  /// The golden points coin (Figma Style=Color). It has its own colours: show it
  /// with `SvgPicture.asset`, not [AppIcon].
  static const pointsCoin = 'assets/icons/points-coin.svg';
  static const finLit = 'assets/icons/fin-lit.svg';

  /// The icon of a course category (`vrt`, as `science-lab`). A generic book when
  /// the category is not known.
  static String forSubject(String? vertical) => switch (vertical) {
    'science-lab' => science,
    'arts' => visualArts,
    'coding' => coding,
    'financial-literacy' => finLit,
    _ => book,
  };

  static const all = [
    home,
    homeSolid,
    skillPassport,
    skillPassportSolid,
    profile,
    profileSolid,
    arrowLeft,
    info,
    image,
    lock,
    visualArts,
    trophy,
    check,
    checkDouble,
    arrowRight,
    close,
    warning,
    clock,
    settings,
    edit,
    successSolid,
    book,
    school,
    science,
    coding,
    finLit,
    pointsCoin,
  ];
}

/// A Figma icon in one colour. The SVG has a fixed dark colour; [color] replaces it.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.asset, {
    super.key,
    this.size = 24,
    this.color = AppTheme.textColor,
  });

  final String asset;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
