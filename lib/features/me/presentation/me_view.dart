import 'dart:async';

import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/gallery/gallery_models.dart' show initialsOf;
import '../../../domain/me/level.dart';
import '../../../domain/me/my_projects.dart';
import '../../../shared/text/first_name.dart';
import '../../../shared/text/subject_label.dart';
import '../../../shared/widgets/app_header.dart'
    show PointsCoin, PostOnboardingBrand;
import '../../../core/theme/app_text.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_primary_button.dart';
import '../../../shared/widgets/app_tonal_button.dart';
import 'project_journey.dart';
import '../../../shared/widgets/profile_switcher.dart';

/// The body of Me (R-7; design M-ME-01 and M-ME-02): the switch-profile strip,
/// the welcome line with the settings button, profile, level, points, "My
/// projects this year". It takes plain data so it is easy to test. v1 leaves
/// out signing out (R-35). "Edit profile" and the settings button open screens
/// that are only the design for now: nothing is saved (no profile API yet).
class MeView extends StatelessWidget {
  const MeView({
    required this.studentName,
    required this.grade,
    required this.school,
    required this.points,
    required this.level,
    required this.projects,
    required this.onSwitchProfile,
    required this.onSettings,
    required this.onEditProfile,
    required this.onOpenProject,
    required this.onStartActivity,
    this.startLabel,
    this.canStartNext = true,
    this.subject,
    this.canSwitchProfile = true,
    this.profilePanel,
    super.key,
  });

  /// Desktop: shown instead of the profile card (the edit form, Figma ME-03).
  final Widget? profilePanel;

  final String studentName;
  final String grade;
  final String? school;

  /// The category of the course, for example `science-lab`.
  final String? subject;
  final int points;

  /// Null when the Worker's tiers are not known.
  final LevelProgress? level;
  final List<MyProject> projects;
  final VoidCallback onSwitchProfile;
  final VoidCallback onSettings;
  final VoidCallback onEditProfile;

  /// The "Not Aarav? Switch to your profile" bar only helps when another profile
  /// is on the phone (product bug #10).
  final bool canSwitchProfile;
  final FutureOr<void> Function(MyProject) onOpenProject;
  final VoidCallback onStartActivity;

  /// The words of the start buttons. They follow the milestone (product team, 7
  /// Dec). Null: "Start Activity".
  final String? startLabel;

  /// False while the feedback of the activity the student is on is not seen yet
  /// (R-68): the next project cannot be started before it.
  final bool canStartNext;

  @override
  Widget build(BuildContext context) {
    // A student who has not earned a point yet sees the "start" version.
    final isNew = points == 0;
    if (AppBreakpoints.isWide(context)) return _wide(context, isNew);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (canSwitchProfile)
          SwitchProfileBar(
            studentName: firstName(studentName),
            onSwitchDialog: onSwitchProfile,
          ),
        _Top(name: studentName, isNew: isNew, onSettings: onSettings),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ProfileCard(
                    name: studentName,
                    grade: grade,
                    subject: subject,
                    school: school,
                    level: level,
                    isNew: isNew,
                    onEdit: onEditProfile,
                  ),
                  const SizedBox(height: 16),
                  if (level != null) ...[
                    _LevelCard(
                      level: level!,
                      isNew: isNew,
                      onStart: onStartActivity,
                      label: startLabel,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _PointsCard(points: points),
                  const SizedBox(height: 22),
                  ProjectJourney(
                    projects: projects,
                    studentName: studentName,
                    onOpen: onOpenProject,
                    onStart: onStartActivity,
                    startLabel: startLabel,
                    canStart: canStartNext,
                    subject: subject,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Desktop (Figma F6, ME-01 and ME-02): the page is grey, a white 1200 card
  /// holds the logos, the welcome line and two columns: level, points and the
  /// journey on the left, the 350 wide profile card on the right.
  Widget _wide(BuildContext context, bool isNew) {
    return ColoredBox(
      color: const Color(0xFFF7F7F8),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (canSwitchProfile)
            SwitchProfileBar(
              wide: true,
              studentName: firstName(studentName),
              onSwitchDialog: onSwitchProfile,
            ),
          Padding(
            padding: const EdgeInsets.only(top: 40, bottom: 64),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Container(
                  key: const ValueKey('me-wide-content'),
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PostOnboardingBrand(wide: true),
                      const SizedBox(height: 32),
                      _Top(
                        name: studentName,
                        isNew: isNew,
                        onSettings: onSettings,
                        wide: true,
                      ),
                      const SizedBox(height: 32),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (level != null) ...[
                                  _LevelCard(
                                    wide: true,
                                    level: level!,
                                    isNew: isNew,
                                    onStart: onStartActivity,
                                    label: startLabel,
                                  ),
                                  const SizedBox(height: 32),
                                ],
                                _PointsCard(wide: true, points: points),
                                const SizedBox(height: 32),
                                ProjectJourney(
                                  wide: true,
                                  projects: projects,
                                  studentName: studentName,
                                  onOpen: onOpenProject,
                                  onStart: onStartActivity,
                                  startLabel: startLabel,
                                  canStart: canStartNext,
                                  subject: subject,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 32),
                          SizedBox(
                            width: 350,
                            child:
                                profilePanel ??
                                _ProfileCard(
                                  wide: true,
                                  name: studentName,
                                  grade: grade,
                                  subject: subject,
                                  school: school,
                                  level: level,
                                  isNew: isNew,
                                  onEdit: onEditProfile,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A Figma desktop text style: [base] with the desktop size and line height.
TextStyle _desk(
  TextStyle base,
  double size,
  double line, {
  FontWeight? weight,
  double? spacing,
}) => base.copyWith(
  fontSize: size,
  height: line / size,
  fontWeight: weight,
  letterSpacing: spacing,
);

/// Figma text-secondary.
const _secondary = Color(0xFF6E6E7A);

/// Figma text-accent.
const _accent = Color(0xFF3E3EA8);

BoxDecoration _card() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: AppTheme.borderColor),
);

/// The white top: the logos, "Welcome Aarav 👋" and the settings button.
class _Top extends StatelessWidget {
  const _Top({
    required this.name,
    required this.isNew,
    required this.onSettings,
    this.wide = false,
  });

  final String name;
  final bool isNew;
  final VoidCallback onSettings;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    if (wide) {
      // Figma ME-01 "Header": title 28 / 36 bold, line 18 / 27, a 48 round button.
      return Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.meWelcome(firstName(name)),
                  style: _desk(
                    AppText.title(),
                    28,
                    36,
                    weight: FontWeight.w700,
                    spacing: -0.14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isNew ? context.l10n.meSubtitleNew : context.l10n.meSubtitle,
                  style: _desk(AppText.bodyLarge(color: _secondary), 18, 27),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: context.l10n.meSettings,
            onPressed: onSettings,
            icon: const AppIcon(AppIcons.settings),
            style: IconButton.styleFrom(
              fixedSize: const Size(48, 48),
              side: const BorderSide(color: AppTheme.borderColor),
            ),
          ),
        ],
      );
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Long-press the logos to see which build this is.
          const PostOnboardingBrand(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.meWelcome(firstName(name)),
                      style: AppText.title(),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isNew
                          ? context.l10n.meSubtitleNew
                          : context.l10n.meSubtitle,
                      style: AppText.body(color: _secondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.meSettings,
                onPressed: onSettings,
                icon: const AppIcon(AppIcons.settings),
                style: IconButton.styleFrom(
                  fixedSize: const Size(48, 48),
                  side: const BorderSide(color: AppTheme.borderColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Design M-ME-01: the initials, the name with a tick, class, subject and
/// school, "My level" with the TAP Buddy picture, and the skill chips.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.grade,
    required this.subject,
    required this.school,
    required this.level,
    required this.isNew,
    required this.onEdit,
    this.wide = false,
  });

  final bool wide;
  final VoidCallback onEdit;
  final String name;
  final String grade;
  final String? subject;
  final String? school;
  final LevelProgress? level;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final skills = [
      context.l10n.meSkill1,
      context.l10n.meSkill2,
      context.l10n.meSkill3,
      context.l10n.meSkill4,
    ];
    if (wide) return _wideCard(context, skills);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Column(
        children: [
          // R-60: initials, never a photo of the student.
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFE8E8FB),
              shape: BoxShape.circle,
            ),
            child: Text(
              initialsOf(name),
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.buttonColor,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.heading(),
                ),
              ),
              const SizedBox(width: 6),
              const AppIcon(
                AppIcons.successSolid,
                size: 20,
                color: AppTheme.successGreen,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              if (grade.isNotEmpty)
                _Fact(AppIcons.book, context.l10n.meClass(grade)),
              if (subjectLabel(context.l10n, subject) case final word?)
                _Fact(AppIcons.forSubject(subject), word),
            ],
          ),
          if (school != null && school!.isNotEmpty) ...[
            const SizedBox(height: 4),
            _Fact(AppIcons.school, school!),
          ],
          const SizedBox(height: 16),
          // Figma "Edit profile" (M-ME-01): 56 high, tonal, radius 12.
          SizedBox(
            key: const ValueKey('edit-profile-button'),
            width: double.infinity,
            child: AppTonalButton(
              label: context.l10n.editProfile,
              height: 56,
              onPressed: onEdit,
            ),
          ),
          if (level != null) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppTheme.borderColor),
            const SizedBox(height: 12),
            Text(
              context.l10n.meMyLevel,
              style: AppText.caption(color: _secondary),
            ),
            const SizedBox(height: 2),
            Text(level!.name, style: AppText.label(color: _accent)),
            // shortcut: every level shows the Bronze pictures until the designer
            // sends the art for Silver, Gold and Platinum. Then pick by level.id.
            ...[
              const SizedBox(height: 8),
              Image.asset(
                'assets/profile-screen/bronze-buddy.png',
                height: 190,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ],
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppTheme.borderColor),
          const SizedBox(height: 12),
          if (isNew)
            Text(
              context.l10n.meSkillsNone,
              textAlign: TextAlign.center,
              style: AppText.caption(),
            )
          else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                context.l10n.meSkillsTitle,
                style: AppText.bodyLarge(),
              ),
            ),
            const SizedBox(height: 8),
            // shortcut: the same four tags for every student (R-95). The
            // curriculum team gives the real tags later.
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final skill in skills) _SkillChip(skill)],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Figma ME-01 "Profile Card/desktop" (350 wide, padding 24, gap 20).
  Widget _wideCard(BuildContext context, List<String> skills) {
    const gap = SizedBox(height: 20);
    const line = Divider(height: 1, color: AppTheme.borderColor);
    return Container(
      key: const ValueKey('me-profile-card'),
      padding: const EdgeInsets.all(24),
      decoration: _card(),
      child: Column(
        children: [
          // R-60: initials, never a photo of the student.
          Container(
            width: 80,
            height: 80,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFE8E8FB),
              shape: BoxShape.circle,
            ),
            child: Text(
              initialsOf(name),
              style: _desk(AppText.bodyLarge(color: _accent), 20, 30),
            ),
          ),
          gap,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: _desk(
                    AppText.heading(),
                    22,
                    32,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const AppIcon(
                AppIcons.successSolid,
                size: 24,
                color: AppTheme.successGreen,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              if (grade.isNotEmpty)
                _Fact(AppIcons.book, context.l10n.meClass(grade), wide: true),
              if (subjectLabel(context.l10n, subject) case final word?)
                _Fact(AppIcons.forSubject(subject), word, wide: true),
            ],
          ),
          if (school != null && school!.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Fact(AppIcons.school, school!, wide: true),
          ],
          gap,
          SizedBox(
            key: const ValueKey('edit-profile-button'),
            width: double.infinity,
            height: 80,
            child: FilledButton.icon(
              onPressed: onEdit,
              icon: const AppIcon(AppIcons.edit, size: 24, color: _accent),
              label: Text(
                context.l10n.editProfile,
                style: _desk(
                  AppText.label(color: _accent),
                  18,
                  24,
                  weight: FontWeight.w500,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE8E8FB),
                foregroundColor: _accent,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 32),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          gap,
          line,
          if (level != null) ...[
            gap,
            Text(
              context.l10n.meMyLevel,
              style: AppText.body(color: _secondary),
            ),
            const SizedBox(height: 4),
            Text(
              level!.name,
              style: _desk(
                AppText.label(color: _accent),
                18,
                24,
                weight: FontWeight.w500,
              ),
            ),
            gap,
            // shortcut: every level shows the Bronze picture until the designer
            // sends the art for Silver, Gold and Platinum (as on the phone).
            // Figma crops it (zoomed 174 %); we show the whole picture.
            Image.asset(
              'assets/profile-screen/bronze-buddy.png',
              width: 220,
              height: 275,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox(height: 275),
            ),
            gap,
            line,
          ],
          gap,
          if (isNew)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                context.l10n.meSkillsNone,
                style: _desk(AppText.label(), 18, 24, weight: FontWeight.w500),
              ),
            )
          else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                context.l10n.meSkillsTitle,
                style: _desk(AppText.label(), 18, 24, weight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 12),
            // shortcut: the same four tags for every student (R-95).
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final skill in skills) _SkillChip(skill)],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text, {this.wide = false});

  final bool wide;

  /// A Figma icon (`AppIcons`).
  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppIcon(icon, size: wide ? 18 : 16, color: AppTheme.successGreen),
      SizedBox(width: wide ? 6 : 4),
      Flexible(
        child: Text(
          text,
          maxLines: wide ? 1 : null,
          overflow: wide ? TextOverflow.ellipsis : null,
          // Figma desktop Caption 14 / 20 regular.
          style: wide
              ? AppText.body(color: _secondary)
              : AppText.label(color: _secondary),
        ),
      ),
    ],
  );
}

class _SkillChip extends StatelessWidget {
  const _SkillChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: AppTheme.borderColor),
    ),
    child: Text(text, style: AppText.label()),
  );
}

/// Design M-ME-01: the level, the bar, the points to go and "Start Activity".
class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.isNew,
    required this.onStart,
    this.label,
    this.wide = false,
  });

  final bool wide;
  final LevelProgress level;
  final bool isNew;
  final VoidCallback onStart;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (wide) return _wideCard(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/profile-screen/bronze-thumb.png',
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(width: 44),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.meYourLevel,
                    style: AppText.caption(color: _secondary),
                  ),
                  Text(level.name, style: AppText.heading()),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: level.fraction,
              minHeight: 8,
              backgroundColor: const Color(0xFFE8E8EE),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppTheme.buttonColor,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(_levelText(context, level), style: AppText.label()),
          if (level.nextName != null) ...[
            const SizedBox(height: 2),
            Text(
              isNew
                  ? context.l10n.meFirstActivity
                  : context.l10n.meMorePoints(level.remaining, level.nextName!),
              style: AppText.caption(color: _secondary),
            ),
          ],
          const SizedBox(height: 14),
          AppPrimaryButton(
            label: label ?? context.l10n.meStartActivity,
            onPressed: onStart,
          ),
        ],
      ),
    );
  }

  /// Figma "Level Progress Card/desktop": padding 24, gap 16, badge 80 x 60, bar
  /// 12 high, points row, and an 80 high start button.
  Widget _wideCard(BuildContext context) {
    return Container(
      key: const ValueKey('me-level-card'),
      padding: const EdgeInsets.all(24),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/profile-screen/bronze-thumb.png',
                width: 80,
                height: 60,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox(width: 80),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.meYourLevel,
                    style: AppText.body(color: _secondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    level.name,
                    style: _desk(
                      AppText.heading(),
                      22,
                      32,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const ValueKey('me-level-bar'),
              value: level.fraction,
              minHeight: 12,
              backgroundColor: const Color(0xFFEEEEF1),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppTheme.buttonColor,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _levelText(context, level),
                style: _desk(AppText.label(), 18, 24, weight: FontWeight.w500),
              ),
              if (level.nextName != null)
                Flexible(
                  child: Text(
                    isNew
                        ? context.l10n.meFirstActivity
                        : context.l10n.meMorePoints(
                            level.remaining,
                            level.nextName!,
                          ),
                    textAlign: TextAlign.right,
                    style: AppText.body(color: _secondary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: UnconstrainedBox(
              child: AppPrimaryButton(
                desktop: true,
                labelStyle: _desk(
                  AppText.label(color: Colors.white),
                  18,
                  24,
                  weight: FontWeight.w500,
                ),
                label: label ?? context.l10n.meStartActivity,
                onPressed: onStart,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Design M-ME-01: the total points, and what points are.
class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.points, this.wide = false});
  final int points;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    // Figma "Points Card/desktop": padding 24, gap 16; icon 56 with a 28 coin;
    // the number 28 / 36 bold; the yellow box has 18 / 24 and 18 / 27 texts.
    final pad = wide ? 24.0 : 16.0;
    final icon = wide ? 56.0 : 44.0;
    return Container(
      key: wide ? const ValueKey('me-points-card') : null,
      padding: EdgeInsets.all(pad),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: icon,
                height: icon,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFFFCEFD6), // Figma bg-warn-soft
                  shape: BoxShape.circle,
                ),
                child: PointsCoin(size: wide ? 28 : 24),
              ),
              SizedBox(width: wide ? 16 : 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.meTotalPoints,
                    style: wide
                        ? AppText.body(color: _secondary)
                        : AppText.caption(color: _secondary),
                  ),
                  Text(
                    '$points',
                    style: wide
                        ? _desk(
                            AppText.title(),
                            28,
                            36,
                            weight: FontWeight.w700,
                            spacing: -0.14,
                          )
                        : AppText.title(),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: wide ? 16 : 12),
          Container(
            padding: wide
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
                : const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFCEFD6), // Figma bg-warn-soft
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.mePointsHelpTitle,
                  style: wide
                      ? _desk(AppText.label(), 18, 24, weight: FontWeight.w500)
                      : AppText.label(),
                ),
                SizedBox(height: wide ? 4 : 2),
                Text(
                  context.l10n.mePointsHelp,
                  style: wide
                      ? _desk(AppText.bodyLarge(), 18, 27)
                      : AppText.body(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "120 of 400 points", or just the points at the top level.
String _levelText(BuildContext context, LevelProgress level) {
  final l = context.l10n;
  return level.nextMin == null
      ? l.meLevelPoints(level.label)
      : l.meLevelProgress(level.points, level.nextMin!);
}
