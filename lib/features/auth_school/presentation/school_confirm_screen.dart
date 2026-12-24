import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../domain/auth_school/school_errors.dart';
import '../../../domain/auth_school/school_models.dart';
import '../../../l10n/l10n.dart';
import 'school_class_app_bar.dart';
import 'school_is_this_you_card.dart';
import 'school_navigation.dart';
import 'school_widgets.dart';

/// Step 4 (v5): "Is this you?". `/school/confirm`.
///
/// Now actually rendered with [SchoolClassAppBar] + [SchoolClassStepLayout]
/// (the "Class 7B · ZP School, Wagholi" bar, grey round back button, small
/// co-brand logo tiles top-right) instead of [SchoolStepLayout] -- that's
/// what SL-60 draws in Figma, and [SchoolStepLayout] has no app bar or
/// where-you-are string at all. The one-match path keeps
/// [SchoolIsThisYouCard] exactly as before; two-or-more matches keep the
/// existing [SchoolOptionRow] list, now inside the class app-bar frame
/// instead of the plain one.
///
/// No change needed here for the "not my school" / navigation-loop fix:
/// this screen is reached deep into a single sign-in attempt (after a class
/// and a name match are already staged), and "Not me" here correctly means
/// "go back to name search", not "abandon the school entirely" -- that stays
/// a `context.pop()`, unchanged. The school-level "wrong school" action
/// lives on the screens before this one (entry, welcome, class code), where
/// it actually makes sense to offer.
class SchoolConfirmScreen extends ConsumerStatefulWidget {
  const SchoolConfirmScreen({super.key});

  @override
  ConsumerState<SchoolConfirmScreen> createState() =>
      _SchoolConfirmScreenState();
}

class _SchoolConfirmScreenState extends ConsumerState<SchoolConfirmScreen> {
  String? _pickedStudentId;
  bool _preselected = false;

  Future<void> _confirm(StudentMatch match, MatchSource source) async {
    final ok = await ref
        .read(schoolLoginFlowProvider.notifier)
        .confirmMatch(match, source: source);
    if (ok && mounted) finishSchoolLogin(context, ref);
  }

  void _pick(String studentId) => setState(() => _pickedStudentId = studentId);

  String? _matchSubtitle(BuildContext context, StudentMatch match) {
    final grade = match.grade?.trim() ?? '';
    final division = match.division?.trim() ?? '';
    if (grade.isEmpty && division.isEmpty) return null;
    final label = classShortLabel(grade, division);
    return context.l10n.meClass(label);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final flow = ref.watch(schoolLoginFlowProvider);
    final wide = AppBreakpoints.isWide(context);
    final matches = flow.matches;
    final foundVia = flow.foundVia ?? MatchSource.classRoster;
    final fromSchoolSearch = foundVia == MatchSource.schoolSearch;

    // One match: shown picked, but the student still presses Yes -- a wrong
    // tap signs in as someone else, so even a single result is confirmed,
    // never auto-accepted.
    if (!_preselected && matches.length == 1) {
      _pickedStudentId = matches.first.studentId;
      _preselected = true;
    }
    final picked = matches.where((m) => m.studentId == _pickedStudentId).firstOrNull;

    final error = flow.error;
    final conflict = error != null && isAlreadyInClassError(error);
    final errorText = error == null
        ? null
        : (conflict ? l.schoolAlreadyInClass : schoolErrorText(context, error));

    // SL-60: exactly one match (and no conflict banner to show instead)
    // gets the dedicated centred card rather than the list row.
    final singleMatchCard = matches.length == 1 && !conflict
        ? matches.single
        : null;

    final schoolClass = flow.selectedClass;
    final classLabel = schoolClass == null
        ? ''
        : classShortLabel(schoolClass.grade, schoolClass.division);
    final schoolName = flow.schoolInfo?.schoolName ?? '';

    return SchoolFlowGuard(
      ready: matches.isNotEmpty && flow.selectedClass != null,
      child: SchoolClassStepLayout(
        classLabel: classLabel,
        schoolName: schoolName,
        title: l.schoolConfirmTitle,
        prompt: fromSchoolSearch ? l.schoolConfirmPromptWide : l.schoolConfirmPrompt,
        errorText: errorText,
        onHearAgain: () {},
        children: [
          if (singleMatchCard != null) ...[
            SchoolIsThisYouCard(
              match: singleMatchCard,
              schoolName: flow.schoolInfo?.schoolName,
            ),
            const SizedBox(height: 16),
          ] else
            for (final (i, match) in matches.indexed) ...[
              SchoolOptionRow(
                title: match.displayName,
                subtitle: _matchSubtitle(context, match),
                // Only non-null for a cached-roster match -- a
                // search_students row has no phone field at all.
                phoneLast2: match.phoneLast2,
                showAvatar: true,
                index: i,
                selected: _pickedStudentId == match.studentId,
                onSelect: flow.isLoading ? null : () => _pick(match.studentId),
              ),
              const SizedBox(height: 16),
            ],
          if (conflict) ...[
            // Do not retry: the Worker is guarding the student's data.
            schoolPrimaryButton(
              desktop: wide,
              label: l.schoolBackToClass,
              onPressed: () => context.go(AppRoutes.schoolClassSelect),
            ),
          ] else if (picked != null) ...[
            if (wide) const SizedBox(height: 16),
            schoolPrimaryButton(
              desktop: wide,
              label: l.schoolConfirmYes,
              loading: flow.isLoading,
              onPressed: () => _confirm(picked, foundVia),
            ),
          ],
          SizedBox(height: wide ? 24 : 20),
          // "Not me": goes back to the name-search step rather than just
          // clearing the pick in place, so the student has somewhere to
          // actually go -- try another name, or search across the school.
          if (!conflict)
            SchoolTextLink(
              label: l.schoolConfirmNo,
              onPressed: flow.isLoading ? null : () => context.pop(),
            ),
        ],
      ),
    );
  }
}