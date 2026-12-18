// How the school flow recognises the Worker errors it handles itself.
//
// shortcut: matched on the text of the error so this does not depend on how
// `ApiException` stores `code` / `sub_code`. If `ApiException` exposes them,
// compare those fields instead

/// The `school_token` ran out. The flow resolves the school again, once.
bool isUnauthorizedError(Object error) =>
    error.toString().toUpperCase().contains('UNAUTHORIZED');

/// `find_class_by_code` found no class for the typed code (404 `NOT_FOUND`).
/// Drives SL-20a's red-boxes treatment on [SchoolClassCodeScreen] instead of
/// the generic error banner -- a mistyped code is an everyday thing to
/// correct right where it was typed, not a banner elsewhere on the screen.
bool isClassNotFoundError(Object error) {
  final text = error.toString().toUpperCase();
  return text.contains('NOT_FOUND') || text.contains('CLASS_NOT_FOUND');
}

/// Too many wrong class-code tries on this device (429 `RATE_LIMITED` /
/// `TOO_MANY_REQUESTS`). Drives SL-20b -- [SchoolRateLimitedScreen] replaces
/// the class-code form entirely while the device is locked, rather than
/// showing this as just another banner next to a form the student can still
/// (uselessly) keep retrying.
bool isRateLimitedError(Object error) {
  final text = error.toString().toUpperCase();
  return text.contains('RATE_LIMIT') ||
      text.contains('TOO_MANY_REQUESTS') ||
      text.contains('429');
}

/// The student is already enrolled in another class this year (409
/// `CONFLICT`, `sub_code: student_already_in_class`):
/// ```json
/// {"ok": false, "error": {"code": "CONFLICT",
///   "message": "student is already enrolled in Grade 1 A for this academic
///   year; ask a teacher or admin to move them",
///   "sub_code": "student_already_in_class"}}
/// ```
/// A real guard on the Worker: the student must not get past it. Matched two
/// ways, since we do not know exactly what `ApiException.toString()`
/// includes: the sub_code itself, or (failing that) the message's wording.
bool isAlreadyInClassError(Object error) {
  final text = error.toString().toLowerCase();
  return text.contains('student_already_in_class') ||
      text.contains('already enrolled');
}