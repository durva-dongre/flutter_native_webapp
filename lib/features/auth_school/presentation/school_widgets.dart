import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/auth_school/school_models.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/errors/friendly_error.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/app_primary_button.dart';
import '../../../shared/widgets/app_tonal_button.dart';
import '../../../shared/widgets/auth_frame.dart';
import '../../../shared/widgets/codebox_input.dart';
import '../../../shared/widgets/tap_buddy_disc.dart';

/// The fixed prefix every school code starts with. Not shown on screen (see
/// [SchoolCodeField]) -- the student types the whole code themselves -- but
/// still prepended before the code is sent to the Worker (see
/// `SchoolEntryScreen`).
const String schoolCodePrefix = 'SC';

/// How many digits the student types for the school code.
const int schoolCodeLength = 8;

/// How many characters a class code is (v5: `find_class_by_code`, e.g.
/// `JI0K9`) -- letters and digits both, unlike the school code above, which
/// is numeric only. No fixed prefix: the whole code is typed as-is.
///
/// BUG FIX: was 6. The Worker's CLASS_ID_PATTERN
/// (worker/src/handlers/schoolHandlers.ts) validates class codes against
/// `^[A-HJ-NP-Z2-9]{5}$` -- exactly 5 characters, matching
/// tap_lms/tap_lms/doctype/class/class.py's own ALPHABET/CLASS_ID_LENGTH.
/// With this at 6, a correctly-typed 5-character class code could never
/// reach submittable length in the UI at all (the "Next"/confirm button only
/// enables once the typed code reaches [schoolClassCodeLength] characters),
/// so every real class code was unusable from this screen.
const int schoolClassCodeLength = 5;

/// `AppPrimaryButton` already supports `tall: true` for the app's normal
/// 56/64-high button. The school flow asked for something a bit shorter than
/// that everywhere, so every school screen uses `tall: false` (its default,
/// ~48 high) instead, through this one helper -- one place to change if the
/// height should move again.
Widget schoolPrimaryButton({
  required String label,
  required VoidCallback? onPressed,
  bool loading = false,
  bool desktop = false,
}) {
  return AppPrimaryButton(
    desktop: desktop,
    tall: false,
    label: label,
    loading: loading,
    onPressed: onPressed,
  );
}

/// A secondary action button, one tier quieter than [schoolPrimaryButton]
/// (the app's `AppTonalButton` look: soft lavender fill, accent text) but
/// still a real tappable button -- not a faint text link -- for an action
/// that matters as much as the primary one just did (e.g. "search across
/// school"). Reuses `AppTonalButton`, the same widget behind "Ask TAP" in
/// `app_header.dart`.
Widget schoolSecondaryButton({
  required String label,
  required VoidCallback? onPressed,
  bool loading = false,
  bool desktop = false,
}) {
  return AppTonalButton(
    label: label,
    onPressed: loading ? null : onPressed,
    height: desktop ? 56 : 48,
    desktop: desktop,
  );
}

/// The text of an error for the banner, from the app's own `describeError`.
String schoolErrorText(BuildContext context, Object error) =>
    describeError(error, context.l10n).message;

/// Masks a phone number down to its last 2 digits for display, Figma-style
/// (`+91 ••••• ••89`): a `+91 ` prefix, 5 masking dots, then 2 more masking
/// dots fused visually with the real digits so the group reads as one
/// 7-character block the way the mock does. [last2] should be exactly the
/// 2 digits the server sent (`RosterStudent.phoneLast2` /
/// `StudentMatch.phoneLast2`); a value of any other length is still shown
/// as-is rather than guessed at or padded, since a wrong guess is worse than
/// a slightly-off mask.
String maskedPhone(String last2) => '+91 ••••• ••$last2';

/// Sends the student back to the school entry if a screen is opened without
/// what it needs (a hard refresh on web loses the flow state).
class SchoolFlowGuard extends StatelessWidget {
  const SchoolFlowGuard({required this.ready, required this.child, super.key});

  final bool ready;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (ready) return child;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) context.go(AppRoutes.school);
    });
    return const Scaffold(body: SizedBox.shrink());
  }
}

/// The frame every school screen shares: disc, heading, prompt, an optional
/// error banner, then the step's own content. Same sizes as `ProfileSelectScreen`.
///
/// The disc shrinks on a very short mobile viewport (keyboard open, or a
/// small phone) so the step's actual content -- the part the student needs
/// to read and act on -- is never pushed below the fold under a mascot that
/// is purely decorative at that point.
class SchoolStepLayout extends StatelessWidget {
  const SchoolStepLayout({
    required this.title,
    required this.prompt,
    required this.children,
    this.errorText,
    super.key,
  });

  final String title;
  final String prompt;
  final String? errorText;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wide = AppBreakpoints.isWide(context);
    final shortViewport = MediaQuery.sizeOf(context).height < 640;
    final discSize = wide ? 262.8 : (shortViewport ? 108.0 : 160.0);

    return AuthFrame(
      child: SizedBox(
        width: wide ? 560 : double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: TapBuddyDisc(size: discSize)),
            SizedBox(height: wide ? 32 : 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: wide ? 28 : 22,
                height: wide ? 36 / 28 : 28 / 22,
                letterSpacing: wide ? -0.14 : 0,
                fontWeight: FontWeight.w700,
                color: AppTheme.textColor,
              ),
            ),
            SizedBox(height: wide ? 8 : 10),
            Text(
              prompt,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: wide ? 18 : 15,
                height: wide ? 27 / 18 : 22 / 15,
                color: wide ? Colors.black : AppTheme.subheadingColor,
              ),
            ),
            const SizedBox(height: 16),
            if (errorText != null) ...[
              SchoolErrorBanner(text: errorText!),
              const SizedBox(height: 16),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}

/// The same banner as `profile_select_screen.dart` (that one is private).
/// Colors are derived from [AppTheme.dangerText] rather than new hex values,
/// so this banner moves with the theme's one danger color.
class SchoolErrorBanner extends StatelessWidget {
  const SchoolErrorBanner({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.dangerText.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.dangerText.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline_rounded,
              color: AppTheme.dangerText,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.dangerText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A single-line text field in the look of the student rows.
///
/// [prefixText] draws a fixed, non-editable label inside the field before
/// whatever the student types. Not used by [SchoolCodeField] -- that widget
/// has no prefix label on screen -- but kept generic for any other field that
/// still wants one.
///
/// [focusNode] is optional and lets a caller drive focus itself (e.g.
/// autofocusing this field as soon as its screen appears, the way
/// [SchoolNameSearchScreen] does to match Figma SL-40's already-focused,
/// accent-bordered field) without this widget needing to own that node's
/// lifecycle -- the caller creates and disposes it.
class SchoolTextField extends StatelessWidget {
  const SchoolTextField({
    required this.controller,
    required this.hint,
    this.onSubmitted,
    this.onChanged,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.none,
    this.keyboardType,
    this.prefixText,
    this.focusNode,
    super.key,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final TextCapitalization textCapitalization;
  final TextInputType? keyboardType;
  final String? prefixText;

  /// Lets a caller control focus (e.g. autofocus on first appearance). When
  /// omitted, the field manages its own focus the default `TextField` way.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
    return TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      textCapitalization: textCapitalization,
      keyboardType: keyboardType,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: GoogleFonts.inter(
        fontSize: 16,
        height: 24 / 16,
        color: AppTheme.textColor,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(
          fontSize: 16,
          color: AppTheme.subheadingColor,
        ),
        prefixText: prefixText,
        prefixStyle: GoogleFonts.inter(
          fontSize: 16,
          height: 24 / 16,
          fontWeight: FontWeight.w700,
          color: AppTheme.textColor,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        enabledBorder: border(AppTheme.borderColor, 1),
        disabledBorder: border(AppTheme.borderColor, 1),
        focusedBorder: border(AppTheme.buttonColor, 2),
      ),
    );
  }
}

/// A short code entry: [length] digit/letter boxes (Figma SL-20's OTP look),
/// built on the shared [CodeBoxInput]. Used for both the school code
/// ([schoolCodeLength], numeric, [digitsOnly] true) and the class code
/// ([schoolClassCodeLength], letters and digits, [digitsOnly] false) --
/// same widget, same look, just a different length and character set. No
/// prefix label is shown -- the student types the whole code themselves (see
/// [schoolCodePrefix] for where the school code's fixed prefix is still
/// added before it is sent). Takes the full width given to it, so
/// [CodeBoxInput] always has a bounded width to shrink its boxes against on
/// a narrow phone, and never overflows.
class SchoolCodeField extends StatelessWidget {
  const SchoolCodeField({
    required this.length,
    required this.initialValue,
    required this.onChanged,
    this.digitsOnly = true,
    this.enabled = true,
    this.error = false,
    this.onSubmitted,
    super.key,
  });

  /// How many characters this code has.
  final int length;

  /// The code as typed so far (no [schoolCodePrefix] for the school code).
  final String initialValue;

  /// False for a code that also uses letters (the class code); true (the
  /// default) restricts input to digits (the school code).
  final bool digitsOnly;

  final bool enabled;

  /// SL-20a: true turns every box red (the code was resolved and the server
  /// said it doesn't exist) while keeping the typed characters in place, so
  /// the student can check them against what their teacher gave them.
  /// Passed straight through to [CodeBoxInput]'s own `error` flag.
  final bool error;

  /// Called with the code as typed (no [schoolCodePrefix]).
  final ValueChanged<String> onChanged;

  /// Called when Enter/Done is pressed after filling the last box, or as
  /// soon as the code reaches [length] characters.
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: CodeBoxInput(
        length: length,
        initialValue: initialValue,
        enabled: enabled,
        autoFocus: true,
        digitsOnly: digitsOnly,
        error: error,
        keyboardType: digitsOnly ? TextInputType.number : TextInputType.text,
        onChanged: (value) =>
            onChanged(digitsOnly ? value : value.toUpperCase()),
        onSubmitted: onSubmitted,
      ),
    );
  }
}

/// A selectable row: the look of `_StudentRow` in `profile_select_screen.dart`
/// (rounded box, soft fill and 2 px border when picked, Select chip). Used for
/// name matches. [showAvatar] adds the initials circle.
///
/// [subtitle] is shown as-is (e.g. the class line, "Class 7B"); separately,
/// [phoneLast2] -- when non-null -- is rendered underneath via
/// [maskedPhone], matching the Figma SL-40 list ("+91 ••••• ••89") under
/// each name. The two are independent: a row can show a class subtitle, a
/// masked phone, both stacked, or neither.
class SchoolOptionRow extends StatelessWidget {
  const SchoolOptionRow({
    required this.title,
    required this.selected,
    required this.onSelect,
    this.subtitle,
    this.phoneLast2,
    this.showAvatar = false,
    this.index = 0,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// The last 2 digits of this student's phone, as the server sent it
  /// (`RosterStudent.phoneLast2` via `toStudentMatch()`). Null when the
  /// match came from `search_students` instead of the cached roster, since
  /// that endpoint never returns a phone field -- shown as nothing in that
  /// case, not a guess.
  final String? phoneLast2;
  final bool selected;
  final VoidCallback? onSelect;
  final bool showAvatar;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = AppBreakpoints.isWide(context);
    final borderWidth = selected ? 2.0 : 1.0;
    final metaColor = selected ? AppTheme.buttonColor : AppTheme.subheadingColor;
    final chipStyle = GoogleFonts.inter(
      fontSize: wide ? 18 : 13,
      height: wide ? 24 / 18 : 18 / 13,
      fontWeight: FontWeight.w500,
      color: selected ? AppTheme.buttonColor : AppTheme.textColor,
    );
    final selectedLabel = l.profileSelected.replaceAll('✓', '').trim();
    final avatar = wide ? 48.0 : 40.0;
    final phoneLine = phoneLast2 == null || phoneLast2!.isEmpty
        ? null
        : maskedPhone(phoneLast2!);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: (wide ? 16 : 12) - borderWidth,
          vertical: 12 - borderWidth,
        ),
        decoration: BoxDecoration(
          color: selected ? AppTheme.softLavender : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.buttonColor : AppTheme.borderColor,
            width: borderWidth,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (showAvatar) ...[
              Container(
                width: avatar,
                height: avatar,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? Colors.white
                      : (wide && index.isOdd
                          ? AppTheme.chatSuccessBubble
                          : AppTheme.softLavender),
                ),
                child: Text(
                  _initials(title),
                  style: GoogleFonts.inter(
                    fontSize: wide ? 18 : 14,
                    height: wide ? 27 / 18 : 20 / 14,
                    color: AppTheme.buttonColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: wide ? 18 : 15,
                      height: wide ? 27 / 18 : 22 / 15,
                      fontWeight: wide ? FontWeight.w400 : FontWeight.w500,
                      color: AppTheme.textColor,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 18 / 13,
                        color: metaColor,
                      ),
                    ),
                  ],
                  if (phoneLine != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      phoneLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        height: 16 / 12,
                        color: AppTheme.subheadingColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              height: 32,
              constraints: BoxConstraints(minWidth: selected ? 96 : 72),
              padding: EdgeInsets.symmetric(horizontal: (wide ? 16 : 10) - 1),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppTheme.softLavender : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? AppTheme.buttonColor : AppTheme.borderColor,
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
                    const SizedBox(width: 3),
                    AppIcon(
                      AppIcons.check,
                      size: wide ? 22 : 14,
                      color: AppTheme.buttonColor,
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

/// The resolved class, shown back to the student as confirmation right after
/// a class code resolves ("Is this your class?", Figma SL-30) -- grade and
/// division as the headline, teacher and course underneath when the server
/// sent them. Deliberately plainer than [SchoolOptionRow] (no Select chip,
/// nothing to tap): by the time this shows, the class is already resolved,
/// this is just confirming it before the student goes on to name search.
///
/// BUG FIX (ticket 9): the school name was missing on this screen even
/// though it is known by this point (resolved earlier, held in
/// `schoolLoginFlowProvider`'s `schoolInfo`). Added [schoolName] so the
/// caller (`SchoolClassCodeScreen`) can pass it straight in; shown as a
/// third, separate line under the class/teacher block rather than folded
/// into the class heading, since it is a different kind of fact (which
/// school, not which class).
class SchoolClassConfirmCard extends StatelessWidget {
  const SchoolClassConfirmCard({
    required this.schoolClass,
    this.schoolName,
    super.key,
  });

  final SchoolClass schoolClass;

  /// The resolved school's display name (`SchoolInfo.schoolName`). Shown
  /// under the class/teacher block when non-empty.
  final String? schoolName;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final wide = AppBreakpoints.isWide(context);
    final label = classShortLabel(schoolClass.grade, schoolClass.division);
    final course = schoolClass.courseVerticalName;
    final teacher = schoolClass.teacherName;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.softLavender,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.buttonColor, width: 2),
      ),
      child: Column(
        children: [
          Text(
            course == null || course.isEmpty
                ? l.meClass(label)
                : '${l.meClass(label)} · $course',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: wide ? 22 : 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.textColor,
            ),
          ),
          if (teacher != null && teacher.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              teacher,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppTheme.subheadingColor,
              ),
            ),
          ],
          if (schoolName != null && schoolName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              schoolName!,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppTheme.subheadingColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A quiet text button under the main one ("Not me", "Use a different code").
/// Centred, and allowed to wrap onto two lines on a narrow phone without
/// looking ragged -- the text is centre-aligned on every line, not just the
/// button as a whole.
class SchoolTextLink extends StatelessWidget {
  const SchoolTextLink({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 14,
            height: 20 / 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.buttonColor,
          ),
        ),
      ),
    );
  }
}

/// A thin, short rule between two stacked [SchoolTextLink]s on the same
/// screen, so two different actions read as two separate things rather than
/// one run of text. Not a full-width divider -- a short centred one keeps
/// the screen's narrow, centred column feel.
class SchoolLinkDivider extends StatelessWidget {
  const SchoolLinkDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Center(
        child: Container(
          width: 32,
          height: 1,
          color: AppTheme.borderColor,
        ),
      ),
    );
  }
}