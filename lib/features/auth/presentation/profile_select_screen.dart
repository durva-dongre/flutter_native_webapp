import '../../../shared/widgets/app_primary_button.dart';
import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/auth/auth_provider.dart';
import '../../../domain/auth/redeemed_student.dart';
import '../../../domain/profile/profile_provider.dart';
import '../../../domain/program_content/program_content_provider.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/auth_frame.dart';
import '../../../shared/widgets/tap_buddy_disc.dart';

class ProfileSelectScreen extends ConsumerStatefulWidget {
  const ProfileSelectScreen({super.key});

  @override
  ConsumerState<ProfileSelectScreen> createState() =>
      _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends ConsumerState<ProfileSelectScreen> {
  /// The row the student tapped. Continue signs this one in.
  String? _pickedStudentId;
  String? _selectingStudentId;
  String? _errorText;

  Future<void> _selectProfile(RedeemedStudent student) async {
    setState(() {
      _selectingStudentId = student.studentId;
      _errorText = null;
    });

    try {
      final repository = await ref.read(magicLinkRepositoryProvider.future);
      await repository.switchStudent(student.studentId);
      ref.invalidate(activeProfileProvider);
      if (!mounted) return;
      context.go(AppRoutes.home);
    } catch (e) {
      debugPrint('Could not pick a student: $e');
      if (!mounted) return;
      setState(() {
        _selectingStudentId = null;
        _errorText = context.l10n.profileLoadFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profilesAsync = ref.watch(linkRosterProvider);
    final courseNames = ref.watch(courseNameByIdProvider).valueOrNull ?? {};
    final l = context.l10n;
    // Figma M-F1-01 (375) and F1-01 (1440): same shape, bigger sizes on desktop.
    final wide = AppBreakpoints.isWide(context);

    return AuthFrame(
      child: SizedBox(
        width: wide ? 560 : double.infinity,
        child: Column(
          children: [
            TapBuddyDisc(size: wide ? 262.8 : 160),
            SizedBox(height: wide ? 32 : 16),
            Text(
              l.profileWelcome,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: wide ? 28 : 24,
                height: wide ? 36 / 28 : 32 / 24,
                letterSpacing: wide ? -0.14 : 0,
                fontWeight: FontWeight.w700,
                color: AppTheme.textColor,
              ),
            ),
            SizedBox(height: wide ? 8 : 16),
            Text(
              l.profilePickPrompt,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: wide ? 18 : 16,
                height: wide ? 27 / 18 : 24 / 16,
                color: wide ? Colors.black : AppTheme.subheadingColor,
              ),
            ),
            const SizedBox(height: 16),
            if (_errorText != null) ...[
              _ErrorBanner(text: _errorText!),
              const SizedBox(height: 16),
            ],
            profilesAsync.when(
              data: (profiles) => _buildRows(profiles, courseNames, wide),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, stack) => _ErrorBanner(text: l.profilesLoadFailed),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRows(
    List<RedeemedStudent> profiles,
    Map<String, String> courseNames,
    bool wide,
  ) {
    if (profiles.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(
            context.l10n.profilesNone,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTheme.subheadingColor,
            ),
          ),
        ),
      );
    }
    final picked = profiles
        .where((p) => p.studentId == _pickedStudentId)
        .firstOrNull;
    return Column(
      children: [
        for (final (i, profile) in profiles.indexed) ...[
          _StudentRow(
            wide: wide,
            index: i,
            profile: profile,
            subject: courseNames[profile.courseId],
            selected: _pickedStudentId == profile.studentId,
            onSelect: _selectingStudentId == null
                ? () => setState(() => _pickedStudentId = profile.studentId)
                : null,
          ),
          const SizedBox(height: 16),
        ],
        // The design: a Continue button appears after a student is picked. On
        // desktop it sits 32 below the rows (Figma F1-02).
        if (picked != null) ...[
          if (wide) const SizedBox(height: 16),
          AppPrimaryButton(
            desktop: wide,
            tall: true,
            label: context.l10n.buttonContinue,
            loading: _selectingStudentId != null,
            onPressed: () => _selectProfile(picked),
          ),
        ],
      ],
    );
  }
}

/// One student: initials, name, "Class N • subject" and a Select chip. The whole
/// row is the tap target (Figma "Sibling Switch Row v2").
class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.profile,
    required this.subject,
    required this.onSelect,
    required this.selected,
    required this.wide,
    required this.index,
  });

  final RedeemedStudent profile;
  final String? subject;
  final VoidCallback? onSelect;

  /// The picked row: accent-soft fill, a 2 px accent border and a "Selected" chip.
  final bool selected;

  /// The desktop design: bigger text and avatar.
  final bool wide;
  final int index;

  static const _accent = Color(0xFF3E3EA8);
  static const _border = Color(0xFFDEDEE3);
  static const _soft = Color(0xFFE8E8FB);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final borderWidth = selected ? 2.0 : 1.0;
    final metaColor = selected ? _accent : AppTheme.subheadingColor;
    final parts = [
      if (profile.grade.isNotEmpty) l.profileClass(profile.grade),
      if (subject != null && subject!.isNotEmpty) subject!,
    ];
    final metaStyle = GoogleFonts.inter(
      fontSize: 14,
      height: 20 / 14,
      color: metaColor,
    );
    final chipStyle = GoogleFonts.inter(
      fontSize: wide ? 18 : 14,
      height: wide ? 24 / 18 : 18 / 14,
      fontWeight: FontWeight.w500,
      color: selected ? _accent : AppTheme.textColor,
    );
    // Figma "Selected" has a check icon; the copy has its own tick.
    final selectedLabel = l.profileSelected.replaceAll('✓', '').trim();
    final avatar = wide ? 48.0 : 40.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: Container(
        key: selected
            ? ValueKey('student-${profile.studentId}-selected')
            : null,
        // Figma draws the border inside the padding: the row is the same height
        // picked or not.
        padding: EdgeInsets.symmetric(
          horizontal: (wide ? 16 : 12) - borderWidth,
          vertical: 12 - borderWidth,
        ),
        decoration: BoxDecoration(
          color: selected ? _soft : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.buttonColor : _border,
            width: borderWidth,
          ),
        ),
        child: Row(
          children: [
            // Figma avatar-1 and avatar-2 (desktop): the rows take turns.
            Container(
              width: avatar,
              height: avatar,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? Colors.white
                    : (wide && index.isOdd ? const Color(0xFFE4F5EA) : _soft),
              ),
              child: Text(
                _initials(profile.name),
                style: GoogleFonts.inter(
                  fontSize: wide ? 18 : 14,
                  height: wide ? 27 / 18 : 20 / 14,
                  color: _accent,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name.isEmpty ? l.profileStudent : profile.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: wide ? 18 : 16,
                      height: wide ? 27 / 18 : 24 / 16,
                      fontWeight: wide ? FontWeight.w400 : FontWeight.w500,
                      color: AppTheme.textColor,
                    ),
                  ),
                  if (parts.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final (i, part) in parts.indexed) ...[
                          if (i > 0)
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: metaColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          Text(part, style: metaStyle),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              height: 34,
              // The chip is 84 wide ("Select") or 115 ("Selected") in Figma, and
              // grows for a longer word.
              constraints: BoxConstraints(minWidth: selected ? 115 : 84),
              padding: EdgeInsets.symmetric(horizontal: (wide ? 16 : 12) - 1),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _soft : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? AppTheme.buttonColor : _border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    selected ? selectedLabel : l.profileSelect,
                    style: chipStyle,
                  ),
                  if (selected) ...[
                    SizedBox(width: wide ? 0 : 4),
                    AppIcon(
                      AppIcons.check,
                      size: wide ? 24 : 16,
                      color: _accent,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _initials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF5C2C2)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Color(0xFFD34B40),
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFD34B40),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
