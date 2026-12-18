import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/auth_school/school_errors.dart';

/// `school_errors.dart` recognises Worker failures by matching on the text
/// of the thrown error.
void main() {
  group('isUnauthorizedError', () {
    test('matches UNAUTHORIZED in any case', () {
      expect(isUnauthorizedError(Exception('UNAUTHORIZED')), isTrue);
      expect(isUnauthorizedError(Exception('unauthorized')), isTrue);
      expect(isUnauthorizedError(Exception('Unauthorized: token expired')), isTrue);
    });

    test('does not match an unrelated error', () {
      expect(isUnauthorizedError(Exception('NOT_FOUND')), isFalse);
      expect(isUnauthorizedError(Exception('RATE_LIMITED')), isFalse);
      expect(isUnauthorizedError(StateError('boom')), isFalse);
    });
  });

  group('isClassNotFoundError', () {
    test('matches NOT_FOUND', () {
      expect(isClassNotFoundError(Exception('NOT_FOUND')), isTrue);
      expect(isClassNotFoundError(Exception('not_found')), isTrue);
    });

    test('matches CLASS_NOT_FOUND', () {
      expect(isClassNotFoundError(Exception('CLASS_NOT_FOUND')), isTrue);
    });

    test('does not match other errors', () {
      expect(isClassNotFoundError(Exception('UNAUTHORIZED')), isFalse);
      expect(isClassNotFoundError(Exception('RATE_LIMITED')), isFalse);
    });
  });

  group('isRateLimitedError', () {
    test('matches RATE_LIMIT and RATE_LIMITED', () {
      expect(isRateLimitedError(Exception('RATE_LIMIT')), isTrue);
      expect(isRateLimitedError(Exception('RATE_LIMITED')), isTrue);
    });

    test('matches TOO_MANY_REQUESTS', () {
      expect(isRateLimitedError(Exception('TOO_MANY_REQUESTS')), isTrue);
    });

    test('matches a literal 429 in the message', () {
      expect(isRateLimitedError(Exception('HTTP 429')), isTrue);
    });

    test('does not match an unrelated error', () {
      expect(isRateLimitedError(Exception('NOT_FOUND')), isFalse);
    });
  });

  group('isAlreadyInClassError', () {
    test('matches the sub_code, lower case', () {
      expect(
        isAlreadyInClassError(Exception('student_already_in_class')),
        isTrue,
      );
    });

    test('matches the wording "already enrolled", any case', () {
      expect(
        isAlreadyInClassError(
          Exception(
            'student is already enrolled in Grade 1 A for this academic '
            'year; ask a teacher or admin to move them',
          ),
        ),
        isTrue,
      );
      expect(
        isAlreadyInClassError(Exception('Already Enrolled elsewhere')),
        isTrue,
      );
    });

    test('does not match an unrelated conflict', () {
      expect(isAlreadyInClassError(Exception('duplicate request')), isFalse);
      expect(isAlreadyInClassError(Exception('CONFLICT')), isFalse);
    });
  });

  test('the matchers are independent, not mutually exclusive', () {
    final mixed = Exception('NOT_FOUND and also RATE_LIMITED');
    expect(isClassNotFoundError(mixed), isTrue);
    expect(isRateLimitedError(mixed), isTrue);
    expect(isUnauthorizedError(mixed), isFalse);
  });
}