import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:tapapp/domain/me/my_projects.dart';
import 'package:tapapp/features/me/project_text.dart';
import 'package:tapapp/l10n/gen/app_localizations.dart';
import 'package:tapapp/domain/program_content/course_detail_model.dart';
import 'package:tapapp/domain/progress/progress_models.dart';
import 'package:tapapp/domain/submission/feedback_state.dart';

/// R-87: "Projects this year" comes from the submissions and the course's
/// assignments. The labels follow the Figma: pending, given, wrong submission
/// (one label for every work that is not valid: the Worker gives no reason,
/// product team 8 Dec).
CourseUnitModel _unit(String name, String aid) => CourseUnitModel(
  name: name,
  description: '',
  requiredComponents: '',
  difficulty: '',
  xp: 0,
  videos: const [],
  assignments: aid.isEmpty
      ? const []
      : [
          CourseAssignmentModel(
            id: 'a',
            sequence: 1,
            name: 'A',
            description: '',
            type: '',
            difficulty: '',
            steps: const [],
            assignmentId: aid,
          ),
        ],
);

SubmissionInfo _row(
  String aid, {
  String status = 'Completed',
  String result = 'Success - Original',
  int? score = 80,
  int attempt = 1,
  int left = 1,
  String? feedback,
}) => SubmissionInfo(
  id: 'S-$aid',
  assignmentId: aid,
  status: status,
  resultStatus: result,
  score: score,
  attemptNumber: attempt,
  attemptsRemaining: left,
  feedback: feedback,
  createdAt: DateTime.utc(2026, 11, 16, 8),
);

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  final now = DateTime.utc(2026, 11, 16, 12);
  final units = [for (var i = 1; i <= 8; i++) _unit('Unit $i', 'AS-$i')];

  test('a project for each unit, at most 6 a year (R-87)', () {
    expect(buildProjects(units, const [], now: now), hasLength(6));
  });

  test('nothing sent: every project is not started', () {
    final projects = buildProjects(units, const [], now: now);
    expect(projects.every((p) => p.stage == FeedbackStage.notSent), isTrue);
    expect(doneCount(projects), 0);
  });

  test('each state maps to the right label', () {
    final rows = [
      _row('AS-1'),
      _row('AS-2', status: 'Pending', result: 'Pending', score: null),
      _row('AS-3', result: 'Success - Flagged', left: 1),
      _row('AS-4', result: 'Failed', left: 0, attempt: 2),
    ];
    final p = buildProjects(units, rows, now: now);
    expect(p[0].labelOf(_en), 'Feedback given');
    expect(p[1].labelOf(_en), 'Waiting for TAP Buddy’s reply');
    expect(p[2].labelOf(_en), 'Wrong submission');
    // No attempt limit: a failed second attempt is also "send again".
    expect(p[3].labelOf(_en), 'Wrong submission');
    expect(p[4].labelOf(_en), 'Not started');
  });

  test('3 of 6 done counts only valid work', () {
    final rows = [
      _row('AS-1'),
      _row('AS-2'),
      _row('AS-3'),
      _row('AS-4', result: 'Success - Flagged'),
      _row('AS-5', status: 'Pending', result: 'Pending', score: null),
    ];
    final p = buildProjects(units, rows, now: now);
    expect(doneCount(p), 3);
    expect(p.length, 6);
  });

  test('the newest attempt of a project decides its state', () {
    final rows = [
      _row('AS-1', result: 'Failed', attempt: 1),
      _row('AS-1', attempt: 2),
    ];
    expect(
      buildProjects(units, rows, now: now).first.labelOf(_en),
      'Feedback given',
    );
  });

  test('the Worker feedback and the unit name are carried to the detail', () {
    final p = buildProjects(units, [
      _row('AS-1', feedback: 'Great colours!'),
    ], now: now).first;
    expect(p.unitName, 'Unit 1');
    expect(p.feedback, 'Great colours!');
  });

  test('the Worker could not be reached: the saved states are used', () {
    final p = buildProjects(
      units,
      null,
      now: now,
      savedStage: (aid) => aid == 'AS-1' ? FeedbackStage.valid : null,
    );
    expect(p.first.stage, FeedbackStage.valid);
    expect(p[1].stage, FeedbackStage.notSent, reason: 'nothing saved for it');
  });

  group('the text in the project detail', () {
    MyProject withStage(FeedbackStage stage, {String? feedback}) => MyProject(
      unitName: 'U',
      assignmentId: 'AS-1',
      stage: stage,
      feedback: feedback,
    );

    test('given: the Worker feedback', () {
      expect(
        withStage(
          FeedbackStage.valid,
          feedback: 'Great colours!',
        ).detailOf(_en),
        'Great colours!',
      );
    });

    test('given but the Worker sent no text: a plain default', () {
      expect(withStage(FeedbackStage.valid).detailOf(_en), contains('valid'));
    });

    test('pending: no feedback yet, and points come after', () {
      expect(
        withStage(FeedbackStage.waiting).detailOf(_en),
        contains('Points will be provided after feedback'),
      );
    });

    // The product mock (8 Dec) shows only the Worker's text: the "Send again"
    // button already says what to do.
    test('wrong submission: only the Worker reason, or a short default', () {
      expect(
        withStage(FeedbackStage.notValid, feedback: 'Too dark.').detailOf(_en),
        'Too dark.',
      );
      expect(
        withStage(FeedbackStage.notValid).detailOf(_en),
        'This project needs another try.',
      );
    });

    test('not started: says so', () {
      expect(
        withStage(FeedbackStage.notSent).detailOf(_en),
        contains('not sent'),
      );
    });
  });

  test('a unit with no assignment is not a project', () {
    final p = buildProjects(
      [_unit('No work', ''), _unit('Has work', 'AS-1')],
      const [],
      now: now,
    );
    expect(p, hasLength(1));
    expect(p.single.unitName, 'Has work');
  });

  test('pending for days is still "Waiting for TAP Buddy’s reply"', () {
    final old = SubmissionInfo(
      id: 'S',
      assignmentId: 'AS-1',
      status: 'Pending',
      resultStatus: 'Pending',
      createdAt: DateTime.utc(2026, 11, 14),
    );
    expect(
      buildProjects(units, [old], now: now).first.labelOf(_en),
      'Waiting for TAP Buddy’s reply',
    );
  });

  group('the path (design M-ME-01)', () {
    List<PathState> states(List<SubmissionInfo> rows) => [
      for (final n in projectPath(buildProjects(units, rows, now: now)))
        n.state,
    ];

    test('nothing sent: the first project is next, the rest wait', () {
      expect(states(const []), [
        PathState.current,
        PathState.locked,
        PathState.locked,
        PathState.locked,
        PathState.locked,
        PathState.locked,
      ]);
    });

    test('done, then the one in progress, then the locked ones', () {
      expect(states([_row('AS-1'), _row('AS-2')]), [
        PathState.done,
        PathState.done,
        PathState.current,
        PathState.locked,
        PathState.locked,
        PathState.locked,
      ]);
    });

    test('work that waits for feedback is the current project', () {
      final rows = [
        _row('AS-1'),
        _row('AS-2', status: 'Pending', result: 'Pending', score: null),
      ];
      expect(states(rows).sublist(0, 3), [
        PathState.done,
        PathState.current,
        PathState.locked,
      ]);
    });

    test('all done: no current project', () {
      final rows = [for (var i = 1; i <= 6; i++) _row('AS-$i')];
      expect(states(rows).every((s) => s == PathState.done), isTrue);
    });

    test('the numbers start at 1', () {
      final nodes = projectPath(buildProjects(units, const [], now: now));
      expect([for (final n in nodes) n.number], [1, 2, 3, 4, 5, 6]);
    });

    test('a project carries when it was sent and the link to the work', () {
      final row = SubmissionInfo(
        id: 'S1',
        assignmentId: 'AS-1',
        status: 'Completed',
        resultStatus: 'Success - Original',
        score: 80,
        viewUrl: 'https://r2.example/w.jpg',
        createdAt: DateTime.utc(2026, 11, 16, 8),
      );
      final p = buildProjects(units, [row], now: now).first;
      expect(p.viewUrl, 'https://r2.example/w.jpg');
      expect(p.createdAt, DateTime.utc(2026, 11, 16, 8));
    });
  });
}
