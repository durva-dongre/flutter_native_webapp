import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_text.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/gallery/gallery_models.dart' show initialsOf;
import '../../../domain/me/my_projects.dart';
import '../../../domain/submission/feedback_state.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/app_icon.dart';
import '../../../shared/widgets/dashed_circle.dart';
import '../project_text.dart';

/// Figma text-secondary and text-accent.
/// The status badge (clock, check): 1.5 times the Figma 30 (product team).
const _badgeSize = 45.0;

const _secondary = Color(0xFF6E6E7A);
const _accent = Color(0xFF3E3EA8);

/// The school year in "Halfway there! ... 2026–27". shortcut: fixed for v1 (the
/// product team's decision). Change it, or read it from the backend, for the next
/// school year.
const schoolYear = '2026–27';

/// "My projects this year" as a path (design M-ME-01): the projects with valid
/// feedback are done, the first one that is not is where the student is, and
/// the rest are locked. Tapping a done or current project opens it.
///
/// shortcut: every node has the same icon, because no project has art yet. The
/// year in "Halfway there! ... 2026–27" is [schoolYear].
class ProjectJourney extends StatelessWidget {
  const ProjectJourney({
    required this.projects,
    required this.studentName,
    required this.onOpen,
    required this.onStart,
    this.startLabel,
    this.canStart = true,
    this.subject,
    this.wide = false,
    super.key,
  });

  /// Desktop (Figma ME-01): card padding 24 and radius 20, a 22 / 32 title, a
  /// 560 high map, labels 18 / 24 and captions 14 / 20.
  final bool wide;

  /// The category of the course (`science-lab`): it picks the icon of the circles.
  final String? subject;

  final List<MyProject> projects;
  final String studentName;
  final FutureOr<void> Function(MyProject) onOpen;

  /// The start bubble: the student goes to the activity.
  final VoidCallback onStart;

  /// The words in the start bubble. They follow the milestone (product team, 7
  /// Dec). Null: "Start Activity".
  final String? startLabel;

  /// False while the feedback of the activity before is not seen yet (R-68): the
  /// next project then has no start bubble, and a tap opens its sheet.
  final bool canStart;

  /// Figma M-ME-02 (nothing done yet) and M-ME-01 (half done or more). The
  /// number left is the circles not done. Other counts have no copy yet.
  String? _line(BuildContext context) {
    final done = doneCount(projects);
    final total = projects.length;
    if (done == 0) return context.l10n.meJourneyStarts;
    if (done * 2 >= total && done < total) {
      return context.l10n.meHalfway(total - done, schoolYear);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final nodes = projectPath(projects);
    // Figma desktop Caption is 14 / 20; AppText.caption is the phone 12 / 16.
    final small = wide ? AppText.body : AppText.caption;
    return Container(
      key: wide ? const ValueKey('me-journey-card') : null,
      padding: EdgeInsets.all(wide ? 24 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(wide ? 20 : 16),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.meProjectsTitle,
                  style: wide
                      ? AppText.heading().copyWith(
                          fontSize: 22,
                          height: 32 / 22,
                        )
                      : AppText.heading(),
                ),
              ),
              // Figma "Count": a big number and "/ 6 done", in a 36 high pill.
              if (projects.isNotEmpty)
                Container(
                  key: const ValueKey('projects-counter'),
                  height: wide ? 44 : 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8E8FB),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        '${doneCount(projects)}',
                        style: wide
                            ? AppText.heading(
                                color: _accent,
                              ).copyWith(fontSize: 22, height: 32 / 22)
                            : AppText.heading(color: _accent),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        context.l10n.meProjectsOfTotal(projects.length),
                        style: small(color: _accent),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          SizedBox(height: wide ? 4 : 6),
          if (projects.isEmpty)
            Text(context.l10n.meNoProjects, style: small(color: _secondary))
          else ...[
            if (_line(context) case final line?) ...[
              Text(line, style: small(color: _secondary)),
              const SizedBox(height: 4),
            ],
            Text(context.l10n.meProjectsHint, style: small(color: _secondary)),
            SizedBox(height: wide ? 20 : 16),
            _JourneyMap(
              wide: wide,
              nodes: nodes,
              studentName: studentName,
              subject: subject,
              onOpen: onOpen,
              onStart: onStart,
              startLabel: startLabel,
              canStart: canStart,
            ),
          ],
        ],
      ),
    );
  }
}

/// The Figma "Journey map" (M-ME-01): a grey box, 400 high, that scrolls. The
/// path goes up: the finish trophy at the top, then the locked projects, the
/// current one, the done ones, and the start flag at the bottom. The nodes zigzag
/// and have no lines between them. It starts scrolled to the current project.
///
/// Every open node has the icon of the course's subject. The Figma texts
/// "2026-27 complete" and "Start of 2026-27" need the school year, which we do not
/// have, so the trophy has no caption and the flag says only "Start".
class _JourneyMap extends StatefulWidget {
  const _JourneyMap({
    required this.wide,
    required this.nodes,
    required this.studentName,
    required this.subject,
    required this.onOpen,
    required this.onStart,
    required this.startLabel,
    required this.canStart,
  });

  final bool wide;
  final List<PathNode> nodes;
  final String studentName;
  final String? subject;
  final FutureOr<void> Function(MyProject) onOpen;
  final VoidCallback onStart;
  final String? startLabel;
  final bool canStart;

  @override
  State<_JourneyMap> createState() => _JourneyMapState();
}

class _JourneyMapState extends State<_JourneyMap> {
  final _scroll = ScrollController();
  final _currentKey = GlobalKey();

  /// The project whose pop-up is open (Figma "project tapped": a dashed ring).
  String? _selected;

  Future<void> _open(MyProject p) async {
    if (widget.wide) setState(() => _selected = p.assignmentId);
    try {
      await widget.onOpen(p);
    } finally {
      if (mounted && _selected != null) setState(() => _selected = null);
    }
  }

  /// How far each node is from the middle of the map, top to bottom, from the
  /// Figma path. It repeats for a longer year.
  static const _offsets = [85.0, 103.0, 38.0, -19.0, -42.0, -2.0];

  /// The same, from the Figma desktop map (ME-02, 706 wide).
  static const _wideOffsets = [80.0, 110.0, 60.0, -50.0, -110.0, -40.0];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _currentKey.currentContext;
      if (context == null || !_scroll.hasClients) return;
      // Only the map scrolls. `Scrollable.ensureVisible` would also scroll the
      // whole Me page down to the map.
      _scroll.position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.5,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Top to bottom: the last project first.
    final ordered = widget.nodes.reversed.toList();
    return Container(
      key: const ValueKey('journey-map'),
      height: widget.wide ? 560 : 400,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          SingleChildScrollView(
            controller: _scroll,
            child: LayoutBuilder(
              builder: (context, box) {
                // Keep a node inside the box when it is narrower than the Figma 309.
                double at(double dx, double width) {
                  final room = box.maxWidth / 2 - width / 2 - 8;
                  return dx.clamp(-room, room).toDouble();
                }

                // How far node [i] is from the middle. The tag "You are here" (92 wide,
                // 28 to the left of the ring) must fit inside the map, so the current
                // node stays far enough to the right (Figma M-ME-01: 38).
                double nodeDx(int i) {
                  final offsets = widget.wide ? _wideOffsets : _offsets;
                  final offset = offsets[i % offsets.length];
                  return at(
                    ordered[i].state == PathState.current
                        ? math.max(offset, 190 - box.maxWidth / 2)
                        : offset,
                    96,
                  );
                }

                return Column(
                  children: [
                    const SizedBox(height: 16),
                    _Row(
                      dx: at(33, 64),
                      child: Container(
                        key: const ValueKey('journey-finish'),
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const AppIcon(
                          AppIcons.trophy,
                          size: 28,
                          color: Color(0xFF6E6E7A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    for (var i = 0; i < ordered.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 28),
                        child: _Row(
                          dx: nodeDx(i),
                          child: _Node(
                            wide: widget.wide,
                            // The name is centred under the circle: it may be as wide
                            // as the room on the nearer side allows, then it wraps.
                            labelWidth: math.max(
                              96,
                              box.maxWidth - 2 * nodeDx(i).abs() - 16,
                            ),
                            key: ordered[i].state == PathState.current
                                ? _currentKey
                                : null,
                            node: ordered[i],
                            studentName: widget.studentName,
                            subject: widget.subject,
                            onOpen: _open,
                            selected:
                                ordered[i].project.assignmentId == _selected,
                            onStart: widget.onStart,
                            startLabel: widget.startLabel,
                            canStart: widget.canStart,
                          ),
                        ),
                      ),
                    Text(
                      context.l10n.meJourneyStart,
                      style: widget.wide
                          ? AppText.body(color: _secondary)
                          : AppText.caption(color: _secondary),
                    ),
                    const SizedBox(height: 16),
                  ],
                );
              },
            ),
          ),
          // A soft white fade at the top and the bottom (product team, 8 Dec).
          for (final top in [true, false])
            Positioned(
              top: top ? 0 : null,
              bottom: top ? null : 0,
              left: 0,
              right: 0,
              height: widget.wide ? 48 : 32,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: ValueKey(
                    top ? 'journey-fade-top' : 'journey-fade-bottom',
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                      end: top ? Alignment.bottomCenter : Alignment.topCenter,
                      colors: const [Colors.white, Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row as wide as the map, with its child [dx] from the middle. The row has
/// the whole width so a tap on the shifted child still reaches it: Flutter checks
/// a tap against a widget's own box before it applies the shift.
class _Row extends StatelessWidget {
  const _Row({required this.dx, required this.child});

  final double dx;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Transform.translate(
      offset: Offset(dx, 0),
      child: Center(child: child),
    ),
  );
}

class _Node extends StatelessWidget {
  const _Node({
    super.key,
    required this.wide,
    this.selected = false,
    required this.node,
    required this.studentName,
    required this.subject,
    required this.onOpen,
    required this.onStart,
    required this.startLabel,
    required this.canStart,
    required this.labelWidth,
  });

  final bool wide;

  /// Its pop-up is open: a dashed 96 ring around the circle (Figma ME-01).
  final bool selected;
  final PathNode node;
  final String studentName;
  final String? subject;
  final FutureOr<void> Function(MyProject) onOpen;
  final VoidCallback onStart;
  final String? startLabel;
  final bool canStart;

  /// The most the name under the circle may take; a longer name wraps.
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final p = node.project;
    final locked = node.state == PathState.locked;
    final current = node.state == PathState.current;
    final upNext = current && p.stage == FeedbackStage.notSent;

    // Figma: 80 for locked and done (icon 30), 96 for the current (icon 36) with
    // a 124 ring behind it.
    final size = current ? 96.0 : 80.0;
    final plainCircle = Container(
      key: ValueKey('node-circle-${node.state.name}'),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: locked ? const Color(0xFFEEEEF1) : AppTheme.buttonColor,
        // Figma desktop: a flat 6 px shadow under each circle.
        boxShadow: wide
            ? [
                BoxShadow(
                  color: locked
                      ? const Color(0xFFC3C3CC)
                      : const Color(0xFF3E3EA8),
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: AppIcon(
        locked ? AppIcons.lock : AppIcons.forSubject(subject),
        size: current ? 36 : 30,
        color: locked ? _secondary : Colors.white,
      ),
    );

    // Figma "Status badge": 30 at the bottom right of the circle (56 of 80),
    // green with a check when the feedback is given, amber with a clock while it
    // is pending. Work to redo has the dashed ring instead.
    final badge = switch ((node.state, p.stage)) {
      (PathState.done, _) => (
        'node-badge-done',
        const Color(0xFF2FA866),
        AppIcons.check,
        Colors.white,
      ),
      (_, FeedbackStage.waiting) => (
        'node-badge-waiting',
        const Color(0xFFFCEFD6),
        AppIcons.clock,
        const Color(0xFF9A5B00),
      ),
      // Wrong submission (product team, 8 Dec, issue 6): a warning, in red.
      (_, FeedbackStage.notValid) => (
        'node-badge-wrong',
        const Color(0xFFFBE4E4),
        AppIcons.warning,
        AppTheme.dangerText,
      ),
      _ => null,
    };
    // The badge is 1.5 times the Figma size (product team, 7 Dec). Its middle is
    // 2 px outside the edge, at 45 degrees: of the circle, and on the current
    // project of the dotted ring (124), so it peeps out of it.
    final edge = current ? 62.0 : size / 2;
    final badgeOffset = size / 2 + (edge + 2) * 0.7071 - _badgeSize / 2;
    final circle = badge == null
        ? plainCircle
        : SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                plainCircle,
                Positioned(
                  left: badgeOffset,
                  top: badgeOffset,
                  child: Container(
                    key: ValueKey(badge.$1),
                    width: _badgeSize,
                    height: _badgeSize,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badge.$2,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4.5),
                    ),
                    child: AppIcon(badge.$3, size: 21, color: badge.$4),
                  ),
                ),
              ],
            ),
          );

    final label = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          locked ? l.meProjectN(node.number) : p.unitName,
          textAlign: TextAlign.center,
          // Figma desktop Label 18 / 24 medium (the phone has 14 / 18).
          style: wide
              ? AppText.label(
                  color: locked ? _secondary : AppTheme.textColor,
                ).copyWith(fontSize: 18, height: 24 / 18)
              : AppText.label(color: locked ? _secondary : AppTheme.textColor),
        ),
        if (locked || upNext || current || node.state == PathState.done)
          Text(
            locked
                ? l.meUnlocksSoon
                : upNext
                ? l.meUpNext
                : p.labelOf(l),
            // Amber while pending, red for a wrong submission, green when the
            // feedback is given (the same colours as the chip on the project).
            style: (wide ? AppText.body : AppText.caption)(
              color: switch (p.stage) {
                FeedbackStage.waiting => const Color(0xFFB26A00),
                FeedbackStage.notValid => AppTheme.dangerText,
                FeedbackStage.valid => AppTheme.successGreen,
                FeedbackStage.notSent => current ? _accent : _secondary,
              },
            ),
          ),
      ],
    );

    return InkWell(
      onTap: locked ? null : (upNext && canStart ? onStart : () => onOpen(p)),
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (upNext && canStart) ...[
            _StartBubble(label: startLabel, wide: wide),
            const SizedBox(height: 4),
          ],
          if (current)
            // The ring, and "You are here" to its left.
            SizedBox(
              width: 124,
              height: 124,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    key: const ValueKey('node-ring'),
                    width: 124,
                    height: 124,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8E8FB),
                      shape: BoxShape.circle,
                    ),
                  ),
                  // The work waits for feedback or for a redo: the outer circle is
                  // dashed (Figma "Selected ring", tracker #5, PM pending.png).
                  if (p.stage == FeedbackStage.notValid ||
                      p.stage == FeedbackStage.waiting)
                    const DashedCircle(
                      key: ValueKey('node-dashed-ring'),
                      size: 124,
                      color: Color(0xFF5B5BD6),
                      strokeWidth: 3,
                      dash: 6,
                      gap: 4,
                    ),
                  circle,
                  Positioned(
                    right: 124 + 28,
                    top: 17,
                    child: _YouAreHere(studentName: studentName, wide: wide),
                  ),
                ],
              ),
            )
          else if (selected)
            SizedBox(
              width: 80,
              height: 80,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: -8,
                    top: -8,
                    child: const DashedCircle(
                      key: ValueKey('node-selected-ring'),
                      size: 96,
                      color: Color(0xFF5B5BD6),
                      strokeWidth: 3,
                      dash: 6,
                      gap: 4,
                    ),
                  ),
                  circle,
                ],
              ),
            )
          else
            circle,
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: labelWidth),
            child: label,
          ),
        ],
      ),
    );
  }
}

/// The "Start Activity" bubble above the current project: a white box with a
/// purple border and a pointer down to the node (Figma "Start bubble").
class _StartBubble extends StatelessWidget {
  const _StartBubble({this.label, this.wide = false});

  final String? label;
  final bool wide;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        // Figma desktop "Start bubble": 48 high, 24 at the sides, radius 14,
        // border 2, label 18 / 24 medium.
        width: wide ? null : 140,
        height: 48,
        padding: wide ? const EdgeInsets.symmetric(horizontal: 24) : null,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(wide ? 14 : 12),
          border: Border.all(
            color: AppTheme.buttonColor,
            width: wide ? 2 : 1.5,
          ),
        ),
        // widthFactor: on desktop the box is as wide as its label.
        child: Center(
          widthFactor: 1,
          child: Text(
            label ?? context.l10n.meStartActivity,
            style: wide
                ? AppText.label(
                    color: _accent,
                  ).copyWith(fontSize: 18, height: 24 / 18)
                : AppText.label(color: _accent),
          ),
        ),
      ),
      CustomPaint(size: const Size(18, 8), painter: _PointerPainter()),
    ],
  );
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = AppTheme.buttonColor,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// "You are here" with the student's initials, left of the current project (Figma
/// "You are here": a 92 x 24 tag and a 56 avatar).
class _YouAreHere extends StatelessWidget {
  const _YouAreHere({required this.studentName, this.wide = false});

  final String studentName;
  final bool wide;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        // Figma desktop tag: 14 / 20 with 10 / 4 padding (the phone: 12 / 16).
        width: wide ? null : 92,
        height: wide ? 28 : 24,
        padding: wide ? const EdgeInsets.symmetric(horizontal: 10) : null,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.buttonColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          context.l10n.meYouAreHere,
          style: (wide ? AppText.body : AppText.caption)(color: Colors.white),
        ),
      ),
      const SizedBox(height: 6),
      Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFE8E8FB),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Text(
          initialsOf(studentName),
          style: wide
              ? AppText.label(
                  color: _accent,
                ).copyWith(fontSize: 18, height: 24 / 18)
              : AppText.heading(color: _accent),
        ),
      ),
    ],
  );
}
