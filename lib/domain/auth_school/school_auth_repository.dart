import '../../core/cache/cache_keys.dart';
import '../../core/cache/local_cache.dart';
import '../../core/cache/secure_token_store.dart';
import '../../core/network/http_client.dart';
import '../profile/active_profile_model.dart'; 
import 'school_models.dart';

/// Signing in through the school (`/auth/school/*`).
///
/// A different front door to the same house as [MagicLinkRepository]: it ends
/// with a student token in secure storage, an [ActiveProfileModel] in the cache
/// and a one-student roster. The rest of the app does not know which door the
/// student used.
///
/// v5: there is no more class list from `resolve` -- a class is only ever
/// reached by typing its code ([findClassByCode]), and name search is one
/// combined call ([searchStudents]) that tells the caller itself whether it
/// matched the class's own roster or had to fall back school-wide. There is
/// no "register a new student" any more; that endpoint is gone server-side.
class SchoolAuthRepository {
  SchoolAuthRepository(this._http, this._cache, this._store);

  final HttpClient _http;
  final LocalCache _cache;
  final SecureTokenStore _store;

  /// How long a resolved school token is trusted on this device when the
  /// Worker does not say (`expires_in` missing or 0).
  // shortcut: not in the docs we have; check with the Worker team for the
  // school token's real lifetime and use that instead.
  static const Duration _defaultSessionTtl = Duration(hours: 4);

  /// The school code gives the school token. Also saves the session on this
  /// device, so [restoreSession] can reuse it for the next student without
  /// asking for the code again. No class list comes back any more (v5) --
  /// see [findClassByCode] for how a class is found now.
  Future<SchoolInfo> resolveSchool(String schoolId) async {
    final data = await _http.postApi(
      '/auth/school/resolve',
      body: {'school_id': schoolId.trim()},
    );
    final info = SchoolInfo.fromJson(data);
    await _saveSession(schoolId.trim(), info);
    return info;
  }

  /// The only way to find a class now: the student (or teacher, on a lab
  /// computer) types the class code and this resolves it to the class's
  /// grade/division/teacher/course, shown back as confirmation ("Is this
  /// your class?") before the flow goes on to name search.
  Future<SchoolClass> findClassByCode(String schoolToken, String classId) async {
    final data = await _http.postApi(
      '/auth/school/find_class_by_code',
      body: {'class_id': classId.trim()},
      bearer: schoolToken,
    );
    return SchoolClass.fromJson(data);
  }

  /// The class's full roster, with no search query -- used to (a) cache the
  /// list on-device so name search can filter it locally first, and (b)
  /// available later for a plain "pick from this list" screen if wanted.
  /// Caches the result keyed by [classId] (see [cachedRoster]) so a repeat
  /// visit, or an offline local search, does not need the network again.
  Future<List<RosterStudent>> getClassRoster(
    String schoolToken,
    String classId,
  ) async {
    final data = await _http.postApi(
      '/auth/school/get_class_roster',
      body: {'class_id': classId},
      bearer: schoolToken,
    );
    final roster = (data['roster'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => RosterStudent.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    await _cache.setForeverRawList(
      CacheKeys.classRoster(classId),
      roster.map((r) => r.toJson()).toList(),
    );
    return roster;
  }

  /// The roster cached on this device for [classId] (see [getClassRoster]),
  /// or null if nothing has been cached for it yet. Read-only, no network --
  /// this is what the name-search screen filters locally before ever
  /// reaching for [searchStudents].
  List<RosterStudent>? cachedRoster(String classId) {
    final raw = _cache.getForeverList(
      CacheKeys.classRoster(classId),
      (json) => RosterStudent.fromJson(json),
    );
    return raw;
  }

  /// One combined search: the class's own roster first, falling back
  /// school-wide (same grade, excluding students already on another active
  /// class this year) only if nothing matched there. The server reports
  /// which bucket actually matched as `found_via` -- that value must be
  /// passed straight back to [confirm] unchanged, never re-derived on the
  /// client, since it decides whether the Worker's conflict guard runs.
  Future<StudentSearchResult> searchStudents({
    required String schoolToken,
    required String classId,
    required String grade,
    required String nameQuery,
  }) async {
    final data = await _http.postApi(
      '/auth/school/search_students',
      body: {
        'class_id': classId,
        'grade': grade,
        'name_query': nameQuery.trim(),
      },
      bearer: schoolToken,
    );
    return StudentSearchResult.fromJson(data);
  }

  Future<SchoolLoginResult> confirm({
    required String schoolToken,
    required String classId,
    required String studentId,
    required MatchSource foundVia,
  }) async {
    final data = await _http.postApi(
      '/auth/school/confirm',
      body: {
        'class_id': classId,
        'student_id': studentId,
        'found_via': foundVia.toJson(),
      },
      bearer: schoolToken,
    );
    final result = SchoolLoginResult.fromJson(data);
    await _activate(result);
    return result;
  }

  /// The one place where a school sign-in becomes the same as a magic-link
  /// one. No school field goes into [ActiveProfileModel]. This does not
  /// touch the saved school session (`SecureTokenStore.saveSchoolSession`):
  /// clearing the *student's* old sign-in should not sign the device out of
  /// the school, so the next student on this lab computer still skips the
  /// code step.
  Future<void> _activate(SchoolLoginResult r) async {
    // A new sign-in replaces an old one: no old phone token or old siblings.
    await _store.clear();
    await _store.saveStudentToken(r.studentId, r.token);
    await _store.saveActiveStudentId(r.studentId);
    await _cache.setForeverRawList(CacheKeys.linkRoster(), [
      r.toRedeemedStudent().toJson(),
    ]);
    await _cache.setForeverRaw(
      CacheKeys.activeProfile(),
      ActiveProfileModel(
        phone: '',
        learnerId: r.studentId,
        studentName: r.name,
        grade: r.grade,
        language: r.language,
      ).toJson(),
    );
  }

  /// Saves a resolved school so [restoreSession] can skip the code step on
  /// this device until the token's lifetime is up. v5: no more `classes` to
  /// persist here -- a class is resolved by code each time it is needed
  /// (see [findClassByCode]), there is nothing left to round-trip.
  Future<void> _saveSession(String schoolId, SchoolInfo info) async {
    final ttl = info.expiresIn > 0
        ? Duration(seconds: info.expiresIn)
        : _defaultSessionTtl;
    await _store.saveSchoolSession({
      'school_id': schoolId,
      'school_token': info.schoolToken,
      'school_name': info.schoolName,
      'expires_at': DateTime.now().add(ttl).toIso8601String(),
    });
  }

  /// A school resolved earlier on this device (the common "lab computer,
  /// one student after another" case), if its token is still within its
  /// lifetime. Null if nothing is saved, it has expired, or it is damaged.
  Future<SchoolSession?> restoreSession() async {
    final raw = await _store.readSchoolSession();
    if (raw == null) return null;
    final expiresAt = DateTime.tryParse('${raw['expires_at']}');
    final schoolId = (raw['school_id'] ?? '').toString();
    final token = (raw['school_token'] ?? '').toString();
    if (expiresAt == null ||
        !expiresAt.isAfter(DateTime.now()) ||
        schoolId.isEmpty ||
        token.isEmpty) {
      return null;
    }
    return SchoolSession(
      schoolId: schoolId,
      info: SchoolInfo(
        schoolToken: token,
        schoolName: (raw['school_name'] ?? '').toString(),
        expiresIn: expiresAt.difference(DateTime.now()).inSeconds,
      ),
    );
  }

  /// "Wrong school? Use a different code": forgets the saved session so the
  /// next visit to `/school` asks for the code again.
  Future<void> forgetSession() => _store.clearSchoolSession();
}