import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/auth_school/school_models.dart';
import 'school_widgets.dart';

/// SL-60: "Is this you?" -- a centred confirmation card for exactly one
/// match, shown instead of [SchoolOptionRow]'s list look when there is only
/// one name to confirm. Figma: the class bar at top, the heading, "Hear
/// again", a plain white card (avatar, name, "grade · school") and one
/// "Yes, that's me" button below it.
///
/// [SchoolConfirmScreen] already preselects a single match and shows it as a
/// [SchoolOptionRow]; swap that row for this card on that screen's single
/// match path to match Figma exactly. Kept as a standalone widget (not
/// folded into [SchoolOptionRow]) because Figma draws it as a distinct,
/// larger, non-list layout -- there is nothing else to pick alongside it.
///
/// Shows the masked phone (`+91 ••••• ••89`, via [maskedPhone]) under the
/// class line when [match.phoneLast2] is set. That field is only ever
/// populated for a match built from the cached class roster
/// (`RosterStudent.toStudentMatch`) -- a match that came from the server's
/// `search_students` call has no phone field at all, so nothing is shown
/// for it there, which is correct, not a missing value.
class SchoolIsThisYouCard extends StatelessWidget {
  const SchoolIsThisYouCard({
    required this.match,
    this.schoolName,
    super.key,
  });

  final StudentMatch match;

  /// Shown under the class line when known ("ZP School, Wagholi" in Figma).
  final String? schoolName;

  String _initials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final grade = match.grade?.trim() ?? '';
    final division = match.division?.trim() ?? '';
    final classLabel = [
      if (grade.isNotEmpty || division.isNotEmpty)
        classShortLabel(grade, division),
      if (schoolName != null && schoolName!.isNotEmpty) schoolName!,
    ].join(' · ');
    final phoneLine =
        match.phoneLast2 == null || match.phoneLast2!.isEmpty
            ? null
            : maskedPhone(match.phoneLast2!);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.buttonColor, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppTheme.softLavender,
              shape: BoxShape.circle,
            ),
            child: Text(
              _initials(match.displayName),
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppTheme.buttonColor,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            match.displayName,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppTheme.textColor,
            ),
          ),
          if (classLabel.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              classLabel,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppTheme.subheadingColor,
              ),
            ),
          ],
          if (phoneLine != null) ...[
            const SizedBox(height: 2),
            Text(
              phoneLine,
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