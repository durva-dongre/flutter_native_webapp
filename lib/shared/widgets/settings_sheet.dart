import 'package:flutter/material.dart';

import '../../core/theme/app_breakpoints.dart';
import '../../core/theme/app_text.dart';
import '../../l10n/l10n.dart';
import 'app_icon.dart';

/// Opens the Figma "Settings Sheet/mobile" (M-ME-04) from the bottom, 70 below
/// the top, over a dark scrim.
// shortcut: every card is shown disabled (grey, no taps): v1 has no setting that
// works yet (R-17, R-36, R-73, no settings API). Enable a card when it works.
Future<void> showSettingsSheet(BuildContext context, {required String name}) {
  if (AppBreakpoints.isWide(context)) {
    // Desktop (Figma ME-04): a 480 wide drawer from the right edge.
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.l10n.meSettings,
      barrierColor: const Color(0x7312121A),
      pageBuilder: (_, _, _) => Align(
        alignment: Alignment.centerRight,
        child: SettingsSheet(name: name, wide: true),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x801C1C21), // Figma scrim: #1C1C21 at 50%
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height - 70,
    ),
    builder: (_) => SettingsSheet(name: name),
  );
}

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({required this.name, this.wide = false, super.key});

  final String name;

  /// Desktop (Figma ME-04 "Settings Drawer/desktop").
  final bool wide;

  static const _accent = Color(0xFF3E3EA8);
  static const _purple = Color(0xFF5B5BD6);
  static const _soft = Color(0xFFE8E8FB);

  // Figma shows English and Light selected, and the toggle off.
  static const _language = 0;
  static const _theme = 1;
  static const _readAloud = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (wide) return _wideDrawer(context);
    return Container(
      key: const ValueKey('settings-sheet'),
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Color(0xFFF7F7F8),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          _header(context),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _card(l.settingsAppLanguage, [
                  _segmented(
                    const ['English', 'हिंदी', null],
                    _language,
                    otherLabel: l.settingsLangOther,
                  ),
                ]),
                const SizedBox(height: 12),
                _card(l.settingsReadAloud, [_toggle(l.settingsReadAloudHint)]),
                const SizedBox(height: 12),
                _card(l.settingsTheme, [
                  _segmented([
                    l.settingsThemeDefault,
                    l.settingsThemeLight,
                    l.settingsThemeDark,
                  ], _theme),
                ]),
                const SizedBox(height: 12),
                _card(l.settingsAccount, [
                  Text(l.settingsAccountBody(name), style: AppText.body()),
                  _accountButton(
                    l.settingsDeactivate,
                    const Color(0xFF9A5B00),
                    const Color(0xFFFCEFD6),
                  ),
                  _accountButton(
                    l.settingsDelete,
                    const Color(0xFFA33636),
                    Colors.transparent,
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Figma ME-04: 480 wide, grey, radius 20 on the left, padding 48 / 24 / 24;
  /// cards of radius 20 and padding 24 x 16; 80 high buttons.
  Widget _wideDrawer(BuildContext context) {
    final l = context.l10n;
    TextStyle t22() =>
        AppText.heading().copyWith(fontSize: 22, height: 32 / 22);
    Widget card(String title, List<Widget> children) => Opacity(
      key: ValueKey('settings-card-$title'),
      opacity: 0.5, // disabled look, as on the phone
      child: IgnorePointer(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: t22()),
              for (final c in children) ...[const SizedBox(height: 12), c],
            ],
          ),
        ),
      ),
    );
    return Material(
      key: const ValueKey('settings-drawer'),
      color: const Color(0xFFF7F7F8),
      elevation: 0,
      shadowColor: Colors.transparent,
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: 480,
        height: double.infinity,
        decoration: const BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 32,
              offset: Offset(-8, 0),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.meSettings,
                          style: AppText.title().copyWith(
                            fontSize: 28,
                            height: 36 / 28,
                            letterSpacing: -0.14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l.settingsSheetSubtitle,
                          style: AppText.body(color: const Color(0xFF6E6E7A)),
                        ),
                      ],
                    ),
                  ),
                  InkResponse(
                    key: const ValueKey('settings-close'),
                    onTap: () => Navigator.of(context).pop(),
                    radius: 22,
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEEEEF1),
                        shape: BoxShape.circle,
                      ),
                      child: const AppIcon(AppIcons.close, size: 24),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              card(l.settingsAppLanguage, [
                _segmented(
                  const ['English', 'हिंदी', null],
                  _language,
                  otherLabel: l.settingsLangOther,
                  wide: true,
                ),
              ]),
              const SizedBox(height: 12),
              card(l.settingsReadAloud, [
                _toggle(l.settingsReadAloudHint, wide: true),
              ]),
              const SizedBox(height: 12),
              card(l.settingsTheme, [
                _segmented(
                  [
                    l.settingsThemeDefault,
                    l.settingsThemeLight,
                    l.settingsThemeDark,
                  ],
                  _theme,
                  wide: true,
                ),
              ]),
              const SizedBox(height: 12),
              card(l.settingsAccount, [
                Text(
                  l.settingsAccountBody(name),
                  style: AppText.bodyLarge().copyWith(
                    fontSize: 18,
                    height: 27 / 18,
                  ),
                ),
                _accountButton(
                  l.settingsDeactivate,
                  const Color(0xFFA33636),
                  const Color(0xFFFCEFD6),
                  wide: true,
                ),
                _accountButton(
                  l.settingsDelete,
                  const Color(0xFFA33636),
                  Colors.transparent,
                  wide: true,
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) => Container(
    color: Colors.white,
    child: Column(
      children: [
        const SizedBox(height: 8),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: const Color(0xFFC3C3CC),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.meSettings, style: AppText.title()),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.settingsSheetSubtitle,
                      style: AppText.caption(color: const Color(0xFF6E6E7A)),
                    ),
                  ],
                ),
              ),
              // 48 tap target, 44 grey circle (Figma "Close (48 target)").
              InkResponse(
                key: const ValueKey('settings-close'),
                onTap: () => Navigator.of(context).pop(),
                radius: 24,
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEEEEF1),
                      shape: BoxShape.circle,
                    ),
                    child: const AppIcon(AppIcons.close, size: 24),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _card(String title, List<Widget> children) => Opacity(
    key: ValueKey('settings-card-$title'),
    opacity: 0.5, // disabled look
    child: IgnorePointer(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppText.heading()),
            for (final c in children) ...[const SizedBox(height: 12), c],
          ],
        ),
      ),
    ),
  );

  /// A null label is the "Other" segment.
  Widget _segmented(
    List<String?> labels,
    int selected, {
    String? otherLabel,
    bool wide = false,
  }) => ClipRRect(
    borderRadius: BorderRadius.circular(wide ? 20 : 12),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Container(
              height: wide ? 80 : 48,
              alignment: Alignment.center,
              // Figma desktop: a 1 px line above, below and between.
              color: wide ? null : (i == selected ? _purple : _soft),
              decoration: wide
                  ? BoxDecoration(
                      color: i == selected ? _purple : _soft,
                      border: Border(
                        top: const BorderSide(color: Color(0xFFDEDEE3)),
                        bottom: const BorderSide(color: Color(0xFFDEDEE3)),
                        left: i == 1
                            ? BorderSide.none
                            : const BorderSide(color: Color(0xFFDEDEE3)),
                      ),
                    )
                  : null,
              child: Text(
                labels[i] ?? otherLabel!,
                style: wide
                    ? AppText.label(
                        color: i == selected ? Colors.white : _accent,
                      ).copyWith(fontSize: 18, height: 24 / 18)
                    : AppText.labelLarge(
                        color: i == selected ? Colors.white : _accent,
                      ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _toggle(String label, {bool wide = false}) => Row(
    children: [
      Container(
        width: 52,
        height: 32,
        padding: const EdgeInsets.all(3),
        alignment: _readAloud ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: _readAloud ? _purple : const Color(0xFFEEEEF1),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFC3C3CC)),
        ),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFDEDEE3)),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          label,
          style: wide
              ? AppText.bodyLarge().copyWith(fontSize: 18, height: 27 / 18)
              : AppText.body(),
        ),
      ),
    ],
  );

  Widget _accountButton(
    String label,
    Color color,
    Color fill, {
    bool wide = false,
  }) => Container(
    height: wide ? 80 : 48,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(wide ? 20 : 12),
    ),
    child: Text(
      label,
      style: wide
          ? AppText.label(color: color).copyWith(fontSize: 18, height: 24 / 18)
          : AppText.labelLarge(color: color),
    ),
  );
}
