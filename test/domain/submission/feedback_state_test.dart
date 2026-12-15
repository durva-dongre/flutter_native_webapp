import 'package:flutter_test/flutter_test.dart';
import 'package:tapapp/domain/progress/progress_models.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';

/// R-68, R-76, R-83, R-92: where the student's work stands.
SubmissionInfo _row({
  String status = 'Completed',
  String? result = 'Success - Original',
  int? score = 78,
  int attempt = 1,
  int left = 1,
  String? createdAt,
}) => SubmissionInfo(
  id: 'S',
  assignmentId: 'AS-1',
  status: status,
  resultStatus: result,
  score: score,
  attemptNumber: attempt,
  attemptsRemaining: left,
  createdAt: createdAt == null ? null : DateTime.parse(createdAt),
);

void main() {
  final now = DateTime.utc(2026, 11, 16, 12);

  test('no submission: not sent', () {
    expect(feedbackStage(null, now: now), FeedbackStage.notSent);
  });

  group('waiting', () {
    test('pending, sent a few hours ago: waiting', () {
      final row = _row(
        status: 'Pending',
        result: 'Pending',
        score: null,
        createdAt: '2026-11-16T08:00:00Z',
      );
      expect(feedbackStage(row, now: now), FeedbackStage.waiting);
    });

    // Dec 5: the evaluation service was down, so the Worker marked the work
    // `Failed` but left `result_status` at `Pending`. It has not been judged:
    // keep waiting. The product team's service will redrive these.
    test('status Failed with result Pending is still waiting', () {
      final row = _row(
        status: 'Failed',
        result: 'Pending',
        score: null,
        createdAt: '2026-11-16T08:00:00Z',
      );
      expect(row.isValid, isFalse);
      expect(feedbackStage(row, now: now), FeedbackStage.waiting);
    });

    // `status` Failed is a problem on our side (the evaluation service), whatever
    // `result_status` says: the child is not penalised. A judged work has
    // `status` Completed.
    test('status Failed is waiting, whatever the result says', () {
      for (final result in ['Failed', 'Success - Flagged', null]) {
        final row = _row(
          status: 'Failed',
          result: result,
          score: null,
          createdAt: '2026-11-16T08:00:00Z',
        );
        expect(
          feedbackStage(row, now: now),
          FeedbackStage.waiting,
          reason: '$result',
        );
      }
    });

    test('status Completed with result Failed is still not valid', () {
      expect(
        feedbackStage(_row(result: 'Failed'), now: now),
        FeedbackStage.notValid,
      );
    });

    test('processing counts as waiting', () {
      expect(
        feedbackStage(
          _row(status: 'Processing', result: 'Pending'),
          now: now,
        ),
        FeedbackStage.waiting,
      );
    });

    // Dec 5: the Figma has no "slow" text, so waiting never changes.
    test('pending for days: still waiting', () {
      final row = _row(
        status: 'Pending',
        result: 'Pending',
        createdAt: '2026-11-10T11:59:00Z',
      );
      expect(feedbackStage(row, now: now), FeedbackStage.waiting);
    });

    test('no send time known: waiting', () {
      final row = _row(status: 'Pending', result: 'Pending');
      expect(feedbackStage(row, now: now), FeedbackStage.waiting);
    });
  });

  group('result', () {
    test('Success - Original with a score: valid', () {
      expect(feedbackStage(_row(), now: now), FeedbackStage.valid);
    });

    test('flagged, with an attempt left: not valid, can send again', () {
      expect(
        feedbackStage(_row(result: 'Success - Flagged', left: 1), now: now),
        FeedbackStage.notValid,
      );
    });

    test('score 0 is not valid (R-92: the AI failed)', () {
      expect(feedbackStage(_row(score: 0), now: now), FeedbackStage.notValid);
    });

    test('an unknown result value is not valid', () {
      expect(
        feedbackStage(_row(result: 'Needs Retry'), now: now),
        FeedbackStage.notValid,
      );
    });

    // There is no limit on the number of attempts any more: a student sends
    // again until the work is right. Attempt 2, 7 or 20 is never "stuck".
    test('not valid is always "send again", whatever the attempt number', () {
      for (final attempt in [1, 2, 7, 20]) {
        expect(
          feedbackStage(
            _row(result: 'Failed', left: 0, attempt: attempt),
            now: now,
          ),
          FeedbackStage.notValid,
          reason: 'attempt $attempt',
        );
      }
    });

    test('only valid feedback opens the next unit (R-83)', () {
      for (final stage in FeedbackStage.values) {
        expect(
          stage.opensNextUnit,
          stage == FeedbackStage.valid,
          reason: '$stage',
        );
      }
    });
  });

  group('latest submission for an assignment', () {
    test('picks the newest attempt of that assignment only', () {
      final rows = [
        _row(attempt: 1, result: 'Failed'),
        _row(attempt: 2),
        SubmissionInfo(
          id: 'OTHER',
          assignmentId: 'AS-2',
          status: 'Completed',
          attemptNumber: 5,
        ),
      ];
      final latest = latestFor('AS-1', rows);
      expect(latest?.attemptNumber, 2);
      expect(latest?.assignmentId, 'AS-1');
    });

    test('none for that assignment: null', () {
      expect(latestFor('AS-9', [_row()]), isNull);
      expect(latestFor('AS-1', const []), isNull);
    });
  });

  // Seen on the dev Worker (2026-11-27): `last_submission` of `/progress/sync` for
  // a good work has `result_status: "Success - Original"` and NO `score` (only
  // `points` and `points_awarded`, both 0). The app judged it "not valid" because
  // a missing score counted as 0, and showed "I couldn't review your work".
  group('a work with no score field', () {
    final sync = SubmissionInfo.fromJson({
      'submission_id': 'qddxre26mk',
      'assignment_id_link': 'Introduction to animation world Submission-62633',
      'status': 'Completed',
      'result_status': 'Success - Original',
      'points': 0,
      'overall_feedback_translated':
          'Hi Champ, This is Really a very good submission',
      'points_awarded': 0,
      'gems_awarded': 0,
      'context': 'program',
      'attempt_number': 1,
      'attempts_remaining': 999,
      'updated_at': 1795793854,
    });

    test('Success - Original is valid when the Worker sends no score', () {
      expect(sync.score, isNull);
      expect(sync.isValid, isTrue);
      expect(feedbackStage(sync, now: now), FeedbackStage.valid);
    });

    test(
      'a score of exactly 0 (the AI could not judge) is still not valid',
      () {
        expect(_row(score: 0).isValid, isFalse);
      },
    );

    test('flagged or failed is not valid, with or without a score', () {
      for (final result in ['Success - Flagged', 'Failed', 'Pending', null]) {
        expect(
          _row(result: result, score: null).isValid,
          isFalse,
          reason: '$result',
        );
      }
    });
  });

  test('last_submission of /sync carries the points the work earned', () {
    final row = SubmissionInfo.fromJson({
      'submission_id': 'x',
      'status': 'Completed',
      'result_status': 'Success - Original',
      'points': 0,
      'points_awarded': 10,
    });
    expect(row.pointsAwarded, 10);
    expect(
      SubmissionInfo.fromJson({
        'submission_id': 'y',
        'status': 'x',
      }).pointsAwarded,
      isNull,
    );
  });
}
