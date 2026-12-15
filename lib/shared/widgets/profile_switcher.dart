import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_text.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/auth/auth_provider.dart';
import '../../domain/auth/redeemed_student.dart';
import '../../domain/program_content/program_content_provider.dart';
import '../text/subject_label.dart';
import '../../l10n/l10n.dart';
import 'app_icon.dart';
import 'app_primary_button.dart';

/// Figma "Switch Profile Bar/mobile" (M-ME-01): 72 high, "Not Aarav? Switch to
/// your profile" (Body 14) and a 48 high purple "Switch profile" button.
class SwitchProfileBar extends StatelessWidget {
  const SwitchProfileBar({
    required this.studentName,
    required this.onSwitchDialog,
    this.wide = false,
    super.key,
  });

  final String studentName;
  final VoidCallback onSwitchDialog;

  /// Desktop (Figma ME-01): 64 at the sides, text 20 / 30 and the 64 high button
  /// side by side in the middle.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return ColoredBox(
        color: AppTheme.profileBar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 64),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  context.l10n.profileNotYou(studentName),
                  textAlign: TextAlign.center,
                  style: AppText.bodyLarge().copyWith(
                    fontSize: 20,
                    height: 30 / 20,
                  ),
                ),
              ),
              const SizedBox(width: 32),
              FilledButton(
                onPressed: onSwitchDialog,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.buttonColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 64),
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: Text(
                  context.l10n.profileSwitchButton,
                  style: AppText.labelLarge(
                    color: Colors.white,
                  ).copyWith(fontSize: 18, height: 24 / 18),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ColoredBox(
      color: AppTheme.profileBar,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          // The text may wrap, so the row never overflows on a phone.
          children: [
            Expanded(
              child: Text(
                context.l10n.profileNotYou(studentName),
                style: AppText.body(),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: onSwitchDialog,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.buttonColor,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                context.l10n.profileSwitchButton,
                style: AppText.labelLarge(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the Figma "Switch Profile Sheet/mobile" (M-ME-05) from the bottom, over
/// a dark scrim.
Future<void> showSwitchProfileSheet(
  BuildContext context, {
  required String? activeLearnerId,
  required Future<void> Function(RedeemedStudent) onProfileSelected,
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: Colors.white,
  barrierColor: const Color(0x801C1C21), // Figma scrim: #1C1C21 at 50%
  showDragHandle: false,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (_) => SwitchProfileSheet(
    activeLearnerId: activeLearnerId,
    onProfileSelected: onProfileSelected,
  ),
);

/// Lists the students saved at login (R-34). It needs no phone number and makes
/// no request: switching only changes the saved token.
class SwitchProfileSheet extends ConsumerStatefulWidget {
  const SwitchProfileSheet({
    required this.activeLearnerId,
    required this.onProfileSelected,
    super.key,
  });

  final String? activeLearnerId;
  final Future<void> Function(RedeemedStudent) onProfileSelected;

  @override
  ConsumerState<SwitchProfileSheet> createState() => _SwitchProfileSheetState();
}

class _SwitchProfileSheetState extends ConsumerState<SwitchProfileSheet> {
  /// The row the student has marked. Nothing changes until Continue (Figma
  /// M-ME-05). It starts as the active student.
  String? _pickedId;
  bool _switching = false;

  Future<void> _continue(List<RedeemedStudent> profiles) async {
    final id = _pickedId ?? widget.activeLearnerId;
    if (id == null || id == widget.activeLearnerId) {
      Navigator.of(context).pop();
      return;
    }
    final profile = profiles.where((p) => p.studentId == id).firstOrNull;
    if (profile == null) return;
    setState(() => _switching = true);
    await widget.onProfileSelected(profile);
    if (mounted) setState(() => _switching = false);
  }

  @override
  Widget build(BuildContext context) {
    final profilesAsync = ref.watch(linkRosterProvider);
    final verticals = ref.watch(courseVerticalByIdProvider).valueOrNull ?? {};

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  key: const ValueKey('sheet-grabber'),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC3C3CC),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.profileSwitch,
                          style: AppText.title(),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.profilePickPrompt,
                          style: AppText.caption(
                            color: const Color(0xFF6E6E7A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    key: const ValueKey('sheet-close'),
                    onTap: () => Navigator.of(context).pop(),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEEEEF1),
                        shape: BoxShape.circle,
                      ),
                      child: const AppIcon(AppIcons.close),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: profilesAsync.when(
                data: (profiles) {
                  if (profiles.isEmpty) {
                    return Text(
                      context.l10n.profilesNone,
                      style: AppText.caption(color: const Color(0xFF6E6E7A)),
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < profiles.length; i++) ...[
                        _ProfileRow(
                          profile: profiles[i],
                          subject: subjectLabel(
                            context.l10n,
                            verticals[profiles[i].courseId],
                          ),
                          selected:
                              profiles[i].studentId ==
                              (_pickedId ?? widget.activeLearnerId),
                          onTap: _switching
                              ? null
                              : () => setState(
                                  () => _pickedId = profiles[i].studentId,
                                ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      // Figma: 32 between the last row and Continue.
                      const SizedBox(height: 20),
                      AppPrimaryButton(
                        label: context.l10n.buttonContinue,
                        tall: true,
                        loading: _switching,
                        onPressed: () => _continue(profiles),
                      ),
                    ],
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, stack) => Text(
                  context.l10n.profilesLoadFailed,
                  style: AppText.caption(color: AppTheme.dangerText),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma "Sibling Switch Row/mobile v2": radius 12, padding 12, gap 12, a 40
/// avatar, the name (Label Large), the class (Body), and a chip. The selected
/// row is light purple with the dark purple class line.
class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.profile,
    required this.subject,
    required this.selected,
    required this.onTap,
  });

  final RedeemedStudent profile;

  /// The category of the student's course ("Science"), or null.
  final String? subject;
  final bool selected;
  final VoidCallback? onTap;

  static const _accent = Color(0xFF3E3EA8);
  static const _purple = Color(0xFF5B5BD6);
  static const _secondary = Color(0xFF6E6E7A);

  TextStyle get _metaStyle =>
      AppText.body(color: selected ? _accent : _secondary);

  @override
  Widget build(BuildContext context) {
    final meta = profile.grade.isEmpty
        ? ''
        : context.l10n.meClass(profile.grade);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        key: const ValueKey('profile-row'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8E8FB) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          // Figma: 2 px purple outline when selected, 1 px grey otherwise.
          border: selected
              ? Border.all(color: _purple, width: 2)
              : Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          children: [
            Container(
              key: const ValueKey('profile-avatar'),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Colors.white : const Color(0xFFE8E8FB),
                shape: BoxShape.circle,
              ),
              child: Text(
                _initials(profile.name),
                style: AppText.body(color: _accent),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name.isEmpty
                        ? context.l10n.profileStudent
                        : profile.name,
                    style: AppText.labelLarge(),
                  ),
                  // Figma: "Class 4 • Science". A long subject wraps to a new line.
                  if (meta.isNotEmpty || subject != null)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        if (meta.isNotEmpty) Text(meta, style: _metaStyle),
                        if (meta.isNotEmpty && subject != null)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: selected ? _accent : _secondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        if (subject != null) Text(subject!, style: _metaStyle),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFE8E8FB) : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? _purple : AppTheme.borderColor,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    selected
                        ? context.l10n.profileSheetSelected
                        : context.l10n.profileSheetSwitch,
                    style: AppText.label(
                      color: selected ? _accent : AppTheme.textColor,
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    const AppIcon(AppIcons.check, size: 16, color: _accent),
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
