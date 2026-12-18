import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'school_auth_provider.dart';
import 'school_auth_repository.dart';
import 'school_errors.dart';
import 'school_models.dart';

/// `confirmClassCode`'s outcome: the class code screen needs to tell apart
/// "resolved, go on" from "that code isn't a class here" without throwing,
/// since a wrong code is an everyday typo, not an exceptional failure.
enum ClassCodeOutcome { resolved, failed }

/// `searchStudents`'s outcome. "Searched, however it came out" vs. "the call
/// itself failed" -- empty matches is still [searched], since `found_via`
/// is meaningful even for zero results (the server always reports which
/// bucket it looked in last, see `StudentSearchResult`).
enum StudentSearchOutcome { searched, failed }

/// How many letters a query needs before [filterLocal] bothers computing
/// "did you mean" suggestions (SL-40a) -- one or two letters match too much
/// of the roster to suggest anything useful.
const int _minLettersForCloseMatches = 2;

/// How many "did you mean" suggestions SL-40a shows at most.
const int _maxCloseMatches = 4;

/// Everything the school screens share while one student signs in.
///
/// v5 shape: [selectedClass] is now resolved over the network from a typed
/// code ([SchoolLoginFlowNotifier.confirmClassCode]), not picked out of a
/// list. [matches] + [foundVia] together are the *last* search's result,
/// server-told rather than client-tracked -- there is no more separate
/// "class matches" / "wide matches" pair to keep in sync (see
/// `MatchSource`). [localMatches] is a parallel, offline-only list: an
/// instant filter of the cached class roster, shown immediately as the
/// student types, well before (or instead of) ever calling the server.
/// [closeMatches] is a second, smaller offline-only list: Figma SL-40a's
/// "Did you mean one of these?" suggestions, populated only when
/// [localMatches] comes back empty for a query with enough letters to be
/// worth suggesting against.
class SchoolLoginFlowState {
  const SchoolLoginFlowState({
    this.schoolId = '',
    this.schoolInfo,
    this.selectedClass,
    this.query = '',
    this.localMatches = const [],
    this.closeMatches = const [],
    this.matches = const [],
    this.foundVia,
    this.searched = false,
    this.isLoading = false,
    this.isResolvingClass = false,
    this.error,
  });

  final String schoolId;
  final SchoolInfo? schoolInfo;
  final SchoolClass? selectedClass;
  final String query;

  /// An instant, offline filter of the cached class roster against [query]
  /// -- not a network result. Populated on every keystroke; cleared only
  /// when there is no cached roster or the query is empty.
  final List<StudentMatch> localMatches;

  /// SL-40a: a few near-miss roster names to suggest when [localMatches] is
  /// empty for a query of at least [_minLettersForCloseMatches] letters --
  /// e.g. "Zara" with no exact hit still suggests "Zaara Khan" and "Zahra
  /// Shaikh". Computed the same offline pass as [localMatches], from the
  /// same cached roster -- no extra network call.
  final List<StudentMatch> closeMatches;

  /// The last server search's matches (`search_students`'s `results`).
  final List<StudentMatch> matches;

  /// Which bucket [matches] came from, as the server reported it. Null
  /// before any server search has actually run for the current query.
  final MatchSource? foundVia;

  /// True once a server search has actually run for [query] (so "no
  /// matches" can be told apart from "nobody searched the server yet").
  final bool searched;

  final bool isLoading;

  /// True only while [SchoolLoginFlowNotifier.confirmClassCode] itself is
  /// in flight -- kept separate from [isLoading] so the class-code screen
  /// can show its own small loading state without the rest of the flow
  /// reading "loading" for an unrelated call.
  final bool isResolvingClass;

  final Object? error;

  SchoolLoginFlowState copyWith({
    SchoolInfo? schoolInfo,
    SchoolClass? selectedClass,
    String? query,
    List<StudentMatch>? localMatches,
    List<StudentMatch>? closeMatches,
    List<StudentMatch>? matches,
    MatchSource? foundVia,
    bool clearFoundVia = false,
    bool? searched,
    bool? isLoading,
    bool? isResolvingClass,
    Object? error,
    bool clearError = false,
  }) => SchoolLoginFlowState(
    schoolId: schoolId,
    schoolInfo: schoolInfo ?? this.schoolInfo,
    selectedClass: selectedClass ?? this.selectedClass,
    query: query ?? this.query,
    localMatches: localMatches ?? this.localMatches,
    closeMatches: closeMatches ?? this.closeMatches,
    matches: matches ?? this.matches,
    foundVia: clearFoundVia ? null : (foundVia ?? this.foundVia),
    searched: searched ?? this.searched,
    isLoading: isLoading ?? this.isLoading,
    isResolvingClass: isResolvingClass ?? this.isResolvingClass,
    error: clearError ? null : (error ?? this.error),
  );
}

/// The steps of the school sign-in. The screens stay plain: each one calls one
/// method and shows [SchoolLoginFlowState].
class SchoolLoginFlowNotifier extends StateNotifier<SchoolLoginFlowState> {
  SchoolLoginFlowNotifier(this._ref) : super(const SchoolLoginFlowState());

  final Ref _ref;

  /// The repository, cached the first time anything in this notifier
  /// actually needs it (see [_repo]) -- never forced eagerly. Null until
  /// then.
  ///
  /// This exists so [filterLocal] -- called on every keystroke, and
  /// therefore unable to `await` anything -- can read a real, already-
  /// resolved repository reference instead of racing
  /// schoolAuthRepositoryProvider's own `AsyncValue` with a one-off
  /// `_ref.read(schoolAuthRepositoryProvider).valueOrNull`. That one-off
  /// read was the original bug: if the provider had not yet rebuilt as
  /// `AsyncData` in this container at the exact moment a keystroke
  /// landed -- timing-dependent on rebuild order, not on whether the
  /// repository had actually finished resolving -- `.valueOrNull` read
  /// null. `roster` then fell through to `null`, so both `hits` and
  /// `close` (SL-40a's "did you mean" suggestions) came back empty, with
  /// no exception thrown anywhere: filterLocal has no failure path for
  /// "the repo isn't ready yet" to surface, so the symptom was just an
  /// empty suggestion list that looked like a genuine "no match" rather
  /// than a timing bug.
  ///
  /// An earlier version of this fix set this from a constructor-time
  /// `_ref.listen(schoolAuthRepositoryProvider, ..., fireImmediately:
  /// true)`. That was wrong: `fireImmediately: true` reads the provider
  /// the instant the listener attaches, which forced
  /// schoolAuthRepositoryProvider -- and, inside it, `localCacheProvider`,
  /// whose `LocalCache.open()` starts its own real ten-second internal
  /// timer (see `core/cache/local_cache.dart`) -- to be created eagerly on
  /// the very first `build()` of *any* screen that merely watches
  /// `schoolLoginFlowProvider`, including screens (e.g.
  /// `SchoolLanguageScreen`) that never otherwise touch the repository at
  /// all. Tests for those screens tore down before that stray ten-second
  /// fake timer fired or was cancelled, which `flutter_test` correctly
  /// flags at teardown as "A Timer is still pending even after the widget
  /// tree was disposed." Setting `_resolvedRepo` instead as a side effect
  /// of [_repo] keeps provider creation exactly as lazy as it was before
  /// this fix -- only `resolve`, `restoreSession`, `confirmClassCode`
  /// (via `_warmRosterCache`) and `_authed` ever touch `_repo`, same as
  /// before, and none of them run just from constructing the notifier or
  /// building an unrelated screen.
  SchoolAuthRepository? _resolvedRepo;

  Future<SchoolAuthRepository> get _repo async {
    final repo = await _ref.read(schoolAuthRepositoryProvider.future);
    _resolvedRepo = repo;
    return repo;
  }

  /// A new visit to the school entry starts clean, and the flow's own state
  /// never outlives it -- the school *token* may still be saved on the
  /// device though, see [restoreSession].
  void reset() => state = const SchoolLoginFlowState();

  void clearError() => state = state.copyWith(clearError: true);

  Future<bool> resolve(String schoolId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final info = await (await _repo).resolveSchool(schoolId);
      state = SchoolLoginFlowState(
        schoolId: schoolId.trim(),
        schoolInfo: info,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e);
      return false;
    }
  }

  /// Reuses a school resolved earlier on this device, so a shared lab
  /// computer does not ask for the code again for the next student. Only
  /// restores when [expectedSchoolId] is null (no specific school was asked
  /// for, the usual case) or matches the saved one; otherwise returns false
  /// and leaves the state alone, so the screen falls back to asking for the
  /// code.
  Future<bool> restoreSession({String? expectedSchoolId}) async {
    final saved = await (await _repo).restoreSession();
    if (saved == null) return false;
    if (expectedSchoolId != null && saved.schoolId != expectedSchoolId) {
      return false;
    }
    state = SchoolLoginFlowState(
      schoolId: saved.schoolId,
      schoolInfo: saved.info,
    );
    return true;
  }

  /// "Wrong school? Use a different code": drops the saved session and
  /// starts clean, so the next visit to `/school` asks for the code again.
  Future<void> forgetSchool() async {
    await (await _repo).forgetSession();
    reset();
  }

  /// Resolves a typed class code (`find_class_by_code`) and, on success,
  /// kicks off caching its roster in the background so name search has an
  /// instant local list ready before the student finishes typing a name.
  /// Replaces the old list-based `selectClass` -- this is now a real network
  /// call, so the class-code screen awaits its outcome rather than just
  /// picking an already-fetched object.
  Future<ClassCodeOutcome> confirmClassCode(String code) async {
    state = state.copyWith(isResolvingClass: true, clearError: true);
    try {
      final schoolClass = await _authed(
        (repo, token) => repo.findClassByCode(token, code.trim()),
      );
      state = SchoolLoginFlowState(
        schoolId: state.schoolId,
        schoolInfo: state.schoolInfo,
        selectedClass: schoolClass,
      );
      unawaited(_warmRosterCache(schoolClass.classId));
      return ClassCodeOutcome.resolved;
    } catch (e) {
      state = state.copyWith(isResolvingClass: false, error: e);
      return ClassCodeOutcome.failed;
    }
  }

  /// Fetches and caches the class roster ahead of time, so by the time the
  /// student reaches name search, [localMatches] can filter it with no
  /// spinner. Best-effort: a failure here (offline, token hiccup) is silent
  /// -- name search still works, it just has nothing cached to filter yet
  /// and falls straight through to the server search instead.
  ///
  /// Fully self-contained: this runs detached from its caller (via
  /// `unawaited` in [confirmClassCode]), so nothing it does -- success or
  /// failure -- may ever reach back into `state.isResolvingClass`,
  /// `state.isLoading` or `state.error`, since by the time it starts the
  /// foreground call that kicked it off has already returned its own result
  /// to its own caller. It swallows every exception itself rather than
  /// calling through `_authed` (which, on an auth failure, writes to
  /// `state.schoolInfo` as a side effect) -- a background cache warm-up
  /// must never mutate shared flow state at all, only read it.
  Future<void> _warmRosterCache(String classId) async {
    try {
      final repo = await _repo;
      final token = state.schoolInfo?.schoolToken;
      if (token == null) return;
      await repo.getClassRoster(token, classId);
    } catch (_) {
      // Silent: the cache is a convenience, not a requirement.
    }
  }

  /// Filters the cached roster locally, offline, against [query] -- called
  /// on every keystroke, never hits the network. Matches on a plain
  /// case-insensitive substring of the name, which is enough for the short
  /// class lists this is filtering (a few dozen names at most).
  ///
  /// Reads [_resolvedRepo] (set once by the constructor's provider
  /// listener) rather than re-reading schoolAuthRepositoryProvider's
  /// AsyncValue on every call -- see the constructor's doc comment for why
  /// that one-off read was racy.
  ///
  /// When the substring filter comes back empty for a query with at least
  /// [_minLettersForCloseMatches] letters, also computes [closeMatches]
  /// (SL-40a's "Did you mean one of these?") from the same cached roster:
  /// names that start with the same first letter as the typed query, so a
  /// near-miss like "Zara" still surfaces "Zaara Khan" / "Zahra Shaikh"
  /// instead of leaving the screen empty. Capped to [_maxCloseMatches].
  void filterLocal(String query) {
    final schoolClass = state.selectedClass;
    final trimmed = query.trim();
    if (schoolClass == null || trimmed.isEmpty) {
      state = state.copyWith(
        query: query,
        localMatches: const [],
        closeMatches: const [],
      );
      return;
    }
    final roster = _resolvedRepo?.cachedRoster(schoolClass.classId);
    final needle = trimmed.toLowerCase();
    final hits = (roster ?? const [])
        .where((r) => r.name1.toLowerCase().contains(needle))
        .map((r) => r.toStudentMatch())
        .toList();

    var close = <StudentMatch>[];
    if (hits.isEmpty && needle.length >= _minLettersForCloseMatches) {
      close = (roster ?? const [])
          .where((r) => r.name1.toLowerCase().startsWith(needle[0]))
          .map((r) => r.toStudentMatch())
          .take(_maxCloseMatches)
          .toList();
    }

    state = state.copyWith(
      query: query,
      localMatches: hits,
      closeMatches: close,
    );
  }

  /// The real, server-side search (`search_students`): the class's own
  /// roster first, falling back school-wide in the same call -- the server
  /// reports which bucket actually matched as `found_via` (see
  /// [MatchSource]), which [matches] is then confirmed against, unchanged,
  /// never re-derived here.
  Future<StudentSearchOutcome> searchStudents(String query) async {
    final schoolClass = state.selectedClass;
    final trimmed = query.trim();
    if (schoolClass == null || trimmed.isEmpty) {
      return StudentSearchOutcome.failed;
    }
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      query: query,
    );
    try {
      final result = await _authed(
        (repo, token) => repo.searchStudents(
          schoolToken: token,
          classId: schoolClass.classId,
          grade: schoolClass.grade,
          nameQuery: trimmed,
        ),
      );
      state = state.copyWith(
        isLoading: false,
        matches: result.matches,
        foundVia: result.foundVia,
        searched: true,
      );
      return StudentSearchOutcome.searched;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e);
      return StudentSearchOutcome.failed;
    }
  }

  /// A local (cached-roster) pick, chosen from [SchoolLoginFlowState.localMatches]
  /// rather than a server search. Puts it alone into [SchoolLoginFlowState.matches]
  /// with [MatchSource.classRoster], so the confirm screen can show it and
  /// act on it exactly the same way it shows a server match -- one shared
  /// "is this you?" step, whichever list the name came from.
  void selectLocalMatch(StudentMatch match) {
    state = state.copyWith(
      matches: [match],
      foundVia: MatchSource.classRoster,
      searched: true,
    );
  }

  /// "Yes, that's me": confirms whichever match the student picked, passing
  /// [source] straight through to the Worker as `found_via` -- a local-cache
  /// pick is always [MatchSource.classRoster] (that is where the cache came
  /// from); a server-search pick carries whatever [state.foundVia] the
  /// server itself reported for that search.
  Future<bool> confirmMatch(StudentMatch match, {required MatchSource source}) async {
    final schoolClass = state.selectedClass;
    if (schoolClass == null) return false;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _authed(
        (repo, token) => repo.confirm(
          schoolToken: token,
          classId: schoolClass.classId,
          studentId: match.studentId,
          foundVia: source,
        ),
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e);
      return false;
    }
  }

  /// Runs [call] with the school token. If the token ran out, resolves the
  /// school again with the same code and tries once more, so the student does
  /// not type the code twice.
  Future<T> _authed<T>(
    Future<T> Function(SchoolAuthRepository repo, String token) call,
  ) async {
    final repo = await _repo;
    final info = state.schoolInfo;
    if (info == null) throw StateError('no school resolved');
    try {
      return await call(repo, info.schoolToken);
    } catch (e) {
      if (!isUnauthorizedError(e)) rethrow;
      final fresh = await repo.resolveSchool(state.schoolId);
      state = state.copyWith(schoolInfo: fresh);
      return call(repo, fresh.schoolToken);
    }
  }
}