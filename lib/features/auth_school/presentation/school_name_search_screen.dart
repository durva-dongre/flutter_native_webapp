import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/auth_school/school_auth_provider.dart';
import '../../../domain/auth_school/school_models.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/audio/clip_audio.dart';
import 'school_class_app_bar.dart';
import 'school_navigation.dart' show schoolEntryFreshUri;
import 'school_widgets.dart';

/// Step 3 (v5): "Find your name". `/school/search`.
///
/// Matches Figma SL-40 / SL-40a exactly: the class app bar (grey round back
/// button, "Class 7B · ZP School, Wagholi" centred, co-brand logo tiles
/// top-right -- via [SchoolClassAppBar] / [SchoolClassStepLayout]) instead
/// of the disc-based [SchoolStepLayout]; a bold centred "Find your name"
/// heading with "Then select your name." underneath; a "Hear again" pill; a
/// labelled text field ("Your first name") with a "Type at least 2 letters"
/// helper line under it; and the local roster matches shown live
/// underneath as inline selectable rows.
///
/// BUG FIX (ticket 11: "Hear Again functionality is not working on the
/// Find Your Name screen"): [SchoolClassStepLayout]'s `onHearAgain` was
/// being passed an empty `() {}` stub from this screen, so the pill did
/// nothing. Now wired to the same `clipPlayerProvider` / `speechUrlProvider`
/// pipeline used elsewhere (e.g. the new `SchoolLanguageScreen._hearAgain`,
/// and `HearAgainButton` generally), reading the find-your-name prompt line
/// in whichever language is currently active.
///
/// All text entry on this screen (the name field) already used a plain
/// Flutter `TextField` via [SchoolTextField], which has always supported
/// normal cursor movement/editing -- it was never affected by the
/// [CodeBoxInput] bug (ticket 1), since that bug was specific to the
/// hidden-field-behind-boxes code widget. No change needed there beyond
/// the general [CodeBoxInput] fix elsewhere in this change, but confirmed
/// here for completeness.
class SchoolNameSearchScreen extends ConsumerStatefulWidget {
  const SchoolNameSearchScreen({super.key});

  @override
  ConsumerState<SchoolNameSearchScreen> createState() =>
      _SchoolNameSearchScreenState();
}

/// Figma SL-40a: a query at least this long with zero local matches shows
/// the "No one called X" / "Did you mean one of these?" treatment, offering
/// the closest roster names instead of silently showing nothing. Mirrors
/// `SchoolLoginFlowNotifier`'s own `_minLettersForCloseMatches` -- kept as a
/// separate constant here since the screen only needs it to decide what to
/// render, not to recompute the suggestions themselves.
const int _minLettersForSuggestions = 2;

class _SchoolNameSearchScreenState
    extends ConsumerState<SchoolNameSearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _localError;
  String? _pickedStudentId;

  @override
  void initState() {
    super.initState();
    // Picks up wherever the flow's query already is (e.g. coming back here
    // after "Not me"), and primes the local filter right away.
    _controller.text = ref.read(schoolLoginFlowProvider).query;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.text.isNotEmpty) {
        ref.read(schoolLoginFlowProvider.notifier).filterLocal(_controller.text);
      }
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() => _pickedStudentId = null); // a new query clears the pick
    ref.read(schoolLoginFlowProvider.notifier).filterLocal(value);
  }

  /// SL-40: picking a plain roster match doesn't sign in from here -- it
  /// stages the pick ([selectLocalMatch], tagged [MatchSource.classRoster])
  /// and pushes on to SL-60 ("Is this you?"), which carries the actual
  /// "Yes, that's me" confirmation. Mirrors how a single server-search match
  /// already reaches that same screen from elsewhere in the flow.
  void _pickAndConfirm(StudentMatch match) {
    setState(() => _pickedStudentId = match.studentId);
    ref.read(schoolLoginFlowProvider.notifier).selectLocalMatch(match);
    context.push(AppRoutes.schoolConfirm);
  }

  /// SL-40a: a suggestion is only staged, not pushed anywhere, until the
  /// screen's own "This is me" button is pressed (see [_confirmClose]) --
  /// unlike SL-40's rows, which confirm (and navigate) the moment they're
  /// tapped.
  void _pick(String studentId) => setState(() => _pickedStudentId = studentId);

  /// "Not you? New to this class? Join {class} as a new student" -- despite
  /// the wording, this is the across-school search, not registration: it
  /// looks for the typed name anywhere at the school and, if found, offers
  /// to add that student to this class. Calls the one combined
  /// `search_students` endpoint, which itself reports which bucket matched.
  Future<void> _searchAcrossSchool() async {
    final query = _controller.text.trim();
    if (query.isEmpty) {
      setState(() => _localError = context.l10n.schoolFieldRequired);
      return;
    }
    setState(() {
      _localError = null;
      _pickedStudentId = null;
    });
    await ref.read(schoolLoginFlowProvider.notifier).searchStudents(query);
  }

  /// SL-40a's own "This is me" button: confirms a picked suggestion right
  /// here (no SL-60 stop for this state, matching its own Figma
  /// screenshot).
  Future<void> _confirmClose(StudentMatch match) async {
    final ok = await ref
        .read(schoolLoginFlowProvider.notifier)
        .confirmMatch(match, source: MatchSource.classRoster);
    if (ok && mounted) _finish();
  }

  void _finish() {
    // Mirrors school_navigation.dart's finishSchoolLogin: navigate first,
    // the flow state resets on the next frame once these school screens are
    // no longer in the tree.
    context.go(AppRoutes.home);
  }

  Future<void> _switchSchool() async {
    await ref.read(schoolLoginFlowProvider.notifier).forgetSchool();
    // BUG FIX (navigation-loop fix): route through the guaranteed-fresh
    // `/school?fresh=1` destination rather than a bare `maybePop()`/`go`
    // that a saved session would otherwise auto-restore past.
    if (mounted) context.go(schoolEntryFreshUri());
  }

  /// BUG FIX (ticket 11): previously `onHearAgain: () {}` -- a no-op stub.
  /// Reads the find-your-name prompt line in the active language and plays
  /// it through the same voice pipeline every other "Hear again" affordance
  /// in the app uses.
  void _hearAgain(AppLocalizations l, String lang) {
    final voice = const {'hi': 'hi-IN', 'en': 'en-IN'}[lang] ?? 'en-IN';
    final text = '${l.schoolSearchTitle}. ${l.schoolSearchPrompt}';
    if (text.trim().isEmpty) return;
    final path = 'voice:$voice|$text';
    ref
        .read(clipPlayerProvider.notifier)
        .toggle(path, url: () => ref.read(speechUrlProvider)(text, voice));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final flow = ref.watch(schoolLoginFlowProvider);
    final wide = AppBreakpoints.isWide(context);
    final lang = Localizations.localeOf(context).languageCode;
    final errorText =
        _localError ??
        (flow.error == null ? null : schoolErrorText(context, flow.error!));

    // Once an across-school search has actually run, its result replaces
    // the local list -- the student asked to look further, so that's the
    // list they expect to see, even if it comes back empty.
    final showingServerResult = flow.searched && flow.foundVia != null;
    final matches = showingServerResult ? flow.matches : flow.localMatches;
    final source = showingServerResult
        ? (flow.foundVia ?? MatchSource.schoolSearch)
        : MatchSource.classRoster;

    final trimmedQuery = _controller.text.trim();
    final schoolClass = flow.selectedClass;
    final className = schoolClass == null
        ? ''
        : classShortLabel(schoolClass.grade, schoolClass.division);

    // SL-40a: enough letters typed, nothing in the local roster matched,
    // and no across-school search has already replaced the list with its
    // own (possibly also empty) result. This is the ONLY state that shows
    // the "This is me" button at all -- see the class doc.
    final showingCloseNames = !showingServerResult &&
        matches.isEmpty &&
        trimmedQuery.length >= _minLettersForSuggestions;

    final noneFoundAnywhere =
        showingServerResult && matches.isEmpty && trimmedQuery.isNotEmpty;

    final pickedClose = flow.closeMatches
        .where((m) => m.studentId == _pickedStudentId)
        .firstOrNull;

    return SchoolFlowGuard(
      ready: schoolClass != null,
      child: SchoolClassStepLayout(
        classLabel: className,
        schoolName: flow.schoolInfo?.schoolName ?? '',
        onBack: () => Navigator.of(context).maybePop(),
        title: l.schoolSearchTitle,
        prompt: l.schoolSearchPrompt,
        errorText: errorText,
        onHearAgain: () => _hearAgain(l, lang),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l.schoolNameHint,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.buttonColor,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SchoolTextField(
            controller: _controller,
            focusNode: _focusNode,
            hint: '',
            enabled: !flow.isLoading,
            textCapitalization: TextCapitalization.words,
            onChanged: _onChanged,
            onSubmitted: (_) => _searchAcrossSchool(),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              l.schoolTypeAtLeastTwoLetters,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.subheadingColor,
              ),
            ),
          ),
          SizedBox(height: wide ? 20 : 16),

          if (showingCloseNames) ...[
            // SL-40a: "No one called "Zara" in 7B." / "Did you mean one of
            // these?" -- the local roster had letters typed but nothing
            // matched, so the closest roster names are offered instead of
            // an empty screen.
            Text(
              l.schoolNoOneCalled(trimmedQuery, className),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l.schoolDidYouMean,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppTheme.subheadingColor,
              ),
            ),
            SizedBox(height: wide ? 16 : 12),
            for (final (i, match) in flow.closeMatches.indexed) ...[
              SchoolOptionRow(
                title: match.displayName,
                phoneLast2: match.phoneLast2,
                showAvatar: true,
                index: i,
                selected: _pickedStudentId == match.studentId,
                onSelect: flow.isLoading ? null : () => _pick(match.studentId),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(height: wide ? 8 : 4),
            // SL-40a only: a flat, always-visible "This is me" button --
            // disabled grey until one of the suggestions above is picked,
            // then the real accent button. Confirms right here; SL-40's
            // plain match state instead routes to SL-60 (see
            // [_pickAndConfirm]).
            _ThisIsMeButton(
              label: l.schoolThisIsMe,
              enabled: pickedClose != null,
              loading: flow.isLoading,
              onPressed: pickedClose == null
                  ? null
                  : () => _confirmClose(pickedClose),
            ),
            SizedBox(height: wide ? 24 : 20),
            // "Not you? New to this class? Join {class} as a new student" --
            // the across-school search, not registration (see class doc).
            // One plain text link, not a filled button: SL-40a draws this
            // as the quiet, secondary action under the suggested names and
            // the disabled button, not something competing with them for
            // attention.
            SchoolTextLink(
              label: l.schoolJoinAsNewStudent(className),
              onPressed: flow.isLoading ? null : _searchAcrossSchool,
            ),
          ] else ...[
            if (showingServerResult && source == MatchSource.schoolSearch) ...[
              Text(
                l.schoolConfirmPromptWide,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppTheme.subheadingColor,
                ),
              ),
              SizedBox(height: wide ? 12 : 8),
            ],
            for (final (i, match) in matches.indexed) ...[
              SchoolOptionRow(
                title: match.displayName,
                // Only ever set for a local (cached-roster) match -- the
                // server's search_students response has no phone field, so
                // a server-found row's phoneLast2 is always null here and
                // the row simply shows no phone line for it.
                phoneLast2: match.phoneLast2,
                showAvatar: true,
                index: i,
                selected: _pickedStudentId == match.studentId,
                // SL-40: picking a row stages the match and pushes on to
                // SL-60 ("Is this you?") rather than confirming right away
                // -- there is no "This is me" button in this state (see the
                // class doc), the actual sign-in tap happens on that next
                // screen.
                onSelect: flow.isLoading
                    ? null
                    : () => _pickAndConfirm(match),
              ),
              const SizedBox(height: 12),
            ],
            if (noneFoundAnywhere) ...[
              Text(
                l.schoolNoMatchAnywhere,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppTheme.subheadingColor,
                ),
              ),
              SizedBox(height: wide ? 16 : 12),
            ],
            SizedBox(height: wide ? 12 : 8),
            // "Not you? New to this class? Join {class} as a new student" --
            // still offered here too (e.g. the typed name matched locally
            // but it isn't actually the right student), just with no "This
            // is me" button above it in this state.
            SchoolTextLink(
              label: l.schoolJoinAsNewStudent(className),
              onPressed: flow.isLoading ? null : _searchAcrossSchool,
            ),
          ],
          SizedBox(height: wide ? 12 : 8),
          SchoolTextLink(label: l.schoolSwitchSchool, onPressed: _switchSchool),
        ],
      ),
    );
  }
}

/// SL-40a's "This is me" button: flat and always visible once the
/// close-names suggestions appear, showing a visibly disabled grey state
/// until [enabled] is true -- matching the mock, where the button is a
/// fixture of that state from the moment it loads. Not used by SL-40's
/// plain match state, which has no button of its own at all (it routes to
/// SL-60 instead -- see [_SchoolNameSearchScreenState._pickAndConfirm]).
class _ThisIsMeButton extends StatelessWidget {
  const _ThisIsMeButton({
    required this.label,
    required this.enabled,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final bool enabled;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onPressed : null,
      child: Container(
        height: 48,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? AppTheme.buttonColor : const Color(0xFFE4E4E9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: enabled ? Colors.white : AppTheme.subheadingColor,
                ),
              ),
      ),
    );
  }
}