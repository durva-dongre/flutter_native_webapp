import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/theme/app_breakpoints.dart';
import '../../../shared/widgets/dashed_upload_box.dart';
import 'widgets/class_header_desktop.dart';
import 'widgets/picture_panel_desktop.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import 'ask_tap_launcher.dart';
import '../../../core/theme/app_theme.dart';
import '../models/activity_step.dart';
import '../models/class_chat_message_model.dart';
import '../providers/class_chat_controller.dart';
import '../providers/class_chat_provider.dart';
import '../../../domain/learning_progress/class_session_bootstrap_provider.dart';
import '../../../domain/learning_progress/home_dashboard_provider.dart';
import '../../../domain/learning_progress/resend_on_open.dart';
import '../../../domain/learner/learner_state_provider.dart';
import '../../../shared/widgets/app_header.dart';
import '../../../shared/widgets/load_error_view.dart';
import 'widgets/activity_step_bar.dart';
import 'widgets/quiz_toast.dart';
import 'widgets/chat_scroll.dart';
import 'widgets/class_chat_row.dart';
import 'widgets/class_message_content.dart';
import 'widgets/class_loading_skeleton.dart';
import '../../../shared/text/first_name.dart';
import 'widgets/class_reveal_widgets.dart';
import 'widgets/class_results_cards.dart' show ClassOfflineCard;
import 'widgets/confetti_burst.dart';
import '../../../domain/learning_progress/picture_pieces.dart';
import '../../../domain/progress/app_config_provider.dart';
import 'widgets/picture_badge.dart';

class ClassScreen extends ConsumerStatefulWidget {
  const ClassScreen({super.key});

  @override
  ConsumerState<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends ConsumerState<ClassScreen> {
  final int _attempt = 0;

  @override
  Widget build(BuildContext context) {
    final dashboardAsync = ref.watch(learningDashboardProvider);

    return dashboardAsync.when(
      loading: () => _scaffold(const ClassLoadingSkeleton()),
      error: (_, _) => _buildClassSession(),
      data: (dashboard) {
        return _buildClassSession();
      },
    );
  }

  Widget _buildClassSession() {
    final controllerAsync = ref.watch(classChatControllerProvider(_attempt));

    return _scaffold(
      controllerAsync.when(
        loading: () => const ClassLoadingSkeleton(),
        error: (error, _) {
          if (error is NoUnitAvailableException) {
            return ClassNoActivityBody(
              unitIndex: 0,
              onHome: () => context.go(AppRoutes.home),
            );
          }
          return LoadErrorView(
            error: error,
            onRetry: () {
              ref.invalidate(classSessionBootstrapProvider);
              ref.invalidate(classChatControllerProvider(_attempt));
            },
          );
        },
        data: (controller) => ClassChatView(controller: controller),
      ),
    );
  }

  // No bottom bar on the class screens (product, 15 Dec): only Home, Gallery
  // and Me have it. The back arrow in the header goes to Home.
  Widget _scaffold(Widget body) =>
      Scaffold(backgroundColor: AppTheme.appBackground, body: body);
}

@visibleForTesting
class ClassChatView extends ConsumerStatefulWidget {
  const ClassChatView({required this.controller});

  final ClassChatController controller;

  @override
  ConsumerState<ClassChatView> createState() => _ClassChatViewState();
}

class _ClassChatViewState extends ConsumerState<ClassChatView> {
  final ScrollController _scrollController = ScrollController();
  int _lastMessageCount = 0;

  /// Where each step starts in the thread: tapping a step in the step bar goes
  /// back to it (product bugs #34 and #58).
  ActivityStep? _lastStep;
  bool _stepJustChanged = false;
  final StepStarts _starts = StepStarts();
  final Map<String, GlobalKey> _rowKeys = {};

  /// Messages that were already on screen: they do not play the entrance again
  /// when scrolled back into view.
  final Set<String> _seen = {};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _lastStep = widget.controller.stepBar.current;
    _starts.sync(
      [for (final m in widget.controller.messages) m.id],
      _lastStep,
      stepChanged: false,
    );
    _lastMessageCount = widget.controller.messages.length;
    _seen.addAll(widget.controller.messages.map((m) => m.id));
    // "Send again" from the project sheet was used when the controller was made:
    // clear it, so the next time the classroom opens it is normal.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(resendOnOpenProvider.notifier).state = false;
      _goHomeIfDone();
    });
  }

  @override
  void didUpdateWidget(covariant ClassChatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _lastMessageCount = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(
      const AssetImage(ClassOfflineCard.art),
      context,
      onError: (_, _) {}, // no internet yet: the card shows without the picture
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scrollController.dispose();
    super.dispose();
  }

  void _openPicture() => showRevealSheet(
    context,
    unitIndex: widget.controller.unitIndex,
    pieces: widget.controller.unlockedPictureCount,
  );

  /// The activity is over (or the student left): Home shows the next activity.
  /// This is also after the last points screen (product team, 17 Dec).
  void _goHomeIfDone() {
    final outcome = widget.controller.outcome;
    if (outcome == ClassSessionOutcome.none) return;
    ref.invalidate(learnerStateDataProvider(widget.controller.learnerId));
    context.go(AppRoutes.home);
  }

  void _onControllerChanged() {
    final narrow = MediaQuery.sizeOf(context).width < 640;
    final due = widget.controller.takeRevealSheetDue();
    if (shouldShowRevealSheet(due: due, narrow: narrow)) {
      Future<void>.delayed(revealSheetDelay, () {
        if (mounted) _openPicture();
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _goHomeIfDone();
    });
    final step = widget.controller.stepBar.current;
    if (step != _lastStep) {
      _lastStep = step;
      _stepJustChanged = true;
    }
    final messages = widget.controller.messages;
    final changed = _starts.sync(
      [for (final m in messages) m.id],
      step,
      stepChanged: _stepJustChanged,
    );
    if (changed) {
      if (messages.length > _lastMessageCount) _stepJustChanged = false;
      _lastMessageCount = messages.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      // A picture decodes and a card grows a little after the message appears.
      // Scroll again, so the last card does not stay under the 2/4 badge (QA 14).
      for (final ms in const [250, 700]) {
        Future<void>.delayed(Duration(milliseconds: ms), () {
          if (mounted) _scrollToBottom();
        });
      }
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOut,
    );
  }

  /// The student tapped a step in the step bar: back to where it started.
  void _goToStep(ActivityStep step) {
    final id = _starts.startOf(step);
    final context = id == null ? null : _rowKeys[id]?.currentContext;
    // Not in this thread (for example after a reopen): nothing to go back to.
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }

  Widget _row(ClassChatMessage message) {
    final animate = !_seen.contains(message.id);
    // Seen only after the entrance is over, so a rebuild in between does not
    // cut it short.
    if (animate) {
      Future<void>.delayed(
        const Duration(milliseconds: 400),
        () => _seen.add(message.id),
      );
    }
    return KeyedSubtree(
      key: _rowKeys.putIfAbsent(message.id, GlobalKey.new),
      child: ChatAppear(
        animate: animate,
        child: ClassChatBubbleRow(
          message: message,
          controller: widget.controller,
        ),
      ),
    );
  }

  /// The chat rows in a scroll view with every row built (the thread is short),
  /// so the step bar can always find where a step starts.
  Widget _chatScroll(EdgeInsets padding) => SingleChildScrollView(
    controller: _scrollController,
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final message in widget.controller.messages)
          if (!isToastOnlyFeedback(message)) _row(message),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final showChoiceReveal =
            widget.controller.outcome == ClassSessionOutcome.choice;
        // Design M-C01: the start page has the activity name and no points, no
        // step bar and no picture badge. Design M-C03: the later screens have the
        // points and the step bar, and no name.
        final isVideoStartCheckpoint =
            widget.controller.messages.length == 1 &&
            widget.controller.messages.first.contentType ==
                ClassChatContentType.checkpoint &&
            widget.controller.messages.first.data['action'] == 'video';

        // What this activity has given so far: 0 at the start, more with each
        // step (product team, 7 Dec). Without the point rules, the total.
        final rules = ref.watch(appConfigProvider).valueOrNull?.rules;
        final activityPoints = rules == null
            ? null
            : widget.controller.activityPointsEarned(rules);

        final wide = AppBreakpoints.isWide(context);
        final phoneBadge = MediaQuery.sizeOf(context).width < 640;
        // The badge floats at the bottom right (design M-C03, M-C05).
        return Stack(
          children: [
            Column(
              children: [
                if (wide)
                  ClassHeaderDesktop(
                    title: widget.controller.unitName,
                    points:
                        activityPoints ??
                        widget.controller.displayedTotalPoints,
                    stepState: widget.controller.stepBar,
                    showSteps: !isVideoStartCheckpoint,
                    onBack: () => context.go(AppRoutes.home),
                    onAskTap: () => openAskTapFor(context, widget.controller),
                    onStepTap: _goToStep,
                  )
                else
                  AppHeader(
                    title: isVideoStartCheckpoint
                        ? widget.controller.unitName
                        : '',
                    // The pill shows what THIS activity has earned so far (design
                    // M-C03, product team 7 Dec). Without the rules, the total.
                    pointsAreActivity: activityPoints != null,
                    points:
                        activityPoints ??
                        widget.controller.displayedTotalPoints,
                    showBack: true,
                    showDivider: isVideoStartCheckpoint, // else the step bar's
                    showPoints: !isVideoStartCheckpoint,
                    onBack: () => context.go(AppRoutes.home),
                    onAskTap: () => openAskTapFor(context, widget.controller),
                  ),
                if (!isVideoStartCheckpoint && !wide)
                  ActivityStepBar(
                    state: widget.controller.stepBar,
                    onStepTap: _goToStep,
                  ),
                Expanded(
                  // A right quiz answer is a toast over the chat (PM, Dec 2026).
                  child: QuizToastLayer(
                    listenable: widget.controller,
                    points: rules?.quizPerCorrect,
                    messages: () => widget.controller.messages,
                    child: Container(
                      // Figma M-C01: the start page is white all over.
                      color: isVideoStartCheckpoint && !wide
                          ? Colors.white
                          : AppTheme.appBackground,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final showRail = constraints.maxWidth >= 640;

                          if (isVideoStartCheckpoint && wide) {
                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1200,
                                ),
                                child: ClassCheckpointCard(
                                  message: widget.controller.messages.first,
                                  controller: widget.controller,
                                  fillAvailableHeight: true,
                                ),
                              ),
                            );
                          }

                          if (wide &&
                              widget.controller.messages.isNotEmpty &&
                              widget.controller.messages.last.contentType ==
                                  ClassChatContentType.errorRetry) {
                            // Figma C23 (2189:11804): the error fills the white
                            // 1200 box under the header; no puzzle panel. The
                            // whole width scrolls, so the bar is at the window edge.
                            return SingleChildScrollView(
                              child: Center(
                                child: Container(
                                  key: const ValueKey('class-error-box'),
                                  margin: const EdgeInsets.only(top: 12),
                                  width: double.infinity,
                                  constraints: BoxConstraints(
                                    maxWidth: 1200,
                                    minHeight: constraints.maxHeight - 12,
                                  ),
                                  color: Colors.white,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 24,
                                  ),
                                  child: ClassOfflineCard(
                                    name: firstName(
                                      widget.controller.studentName,
                                    ),
                                    onRetry: widget.controller.retryAfterError,
                                  ),
                                ),
                              ),
                            );
                          }

                          if (wide) {
                            // Figma C03 (2189:11658): a white 920 chat column and
                            // the 240 puzzle panel, 12 under the header, in 1200.
                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1200,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          children: [
                                            Expanded(
                                              child: Container(
                                                key: const ValueKey(
                                                  'class-chat-column',
                                                ),
                                                color: Colors.white,
                                                child: Stack(
                                                  children: [
                                                    _chatScroll(
                                                      const EdgeInsets.fromLTRB(
                                                        32,
                                                        24,
                                                        32,
                                                        16,
                                                      ),
                                                    ),
                                                    // Figma S-02: a file is dragged over.
                                                    Positioned.fill(
                                                      child: ValueListenableBuilder<bool>(
                                                        valueListenable: widget
                                                            .controller
                                                            .fileDragOver,
                                                        builder: (_, over, _) =>
                                                            over
                                                            ? const ChatDropHighlight(
                                                                key: ValueKey(
                                                                  'chat-drop-highlight',
                                                                ),
                                                              )
                                                            : const SizedBox.shrink(),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            if (widget
                                                    .controller
                                                    .isAwaitingContinue &&
                                                !showChoiceReveal)
                                              ClassContinueBar(
                                                onContinue: widget
                                                    .controller
                                                    .continueAfterReview,
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      PicturePanelDesktop(
                                        stepState: widget.controller.stepBar,
                                        feedbackShown:
                                            widget.controller.feedbackShown,
                                        unitIndex: widget.controller.unitIndex,
                                        pieces: showChoiceReveal
                                            ? 4
                                            : widget
                                                  .controller
                                                  .unlockedPictureCount,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }

                          if (isVideoStartCheckpoint) {
                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1060,
                                ),
                                child: ClassCheckpointCard(
                                  message: widget.controller.messages.first,
                                  controller: widget.controller,
                                  fillAvailableHeight: true,
                                ),
                              ),
                            );
                          }

                          // A scroll view with every row built (the thread is short),
                          // so the step bar can always find where a step starts.
                          final chatColumn = _chatScroll(
                            const EdgeInsets.fromLTRB(
                              16,
                              20,
                              16,
                              PictureBadge.clearance,
                            ),
                          );

                          if (!showRail) {
                            // At the top, as tall as the screen: a short chat
                            // starts under the step bar, not in the middle
                            // (PM watch.png, Figma M-C03).
                            return Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 760,
                                ),
                                child: Container(
                                  height: constraints.maxHeight,
                                  color: AppTheme.classroomBackground,
                                  child: chatColumn,
                                ),
                              ),
                            );
                          }

                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1060),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        60,
                                        14,
                                        0,
                                        14,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 700,
                                        ),
                                        child: Container(
                                          color: AppTheme.classroomBackground,
                                          child: chatColumn,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 260,
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        34,
                                        20,
                                        16,
                                        20,
                                      ),
                                      child: ClassRevealRail(
                                        unitIndex: widget.controller.unitIndex,
                                        revealProgress: showChoiceReveal
                                            ? 1
                                            : widget.controller.revealProgress,
                                        studentName:
                                            widget.controller.studentName,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                if (!wide &&
                    widget.controller.isAwaitingContinue &&
                    !showChoiceReveal)
                  ClassContinueBar(
                    onContinue: widget.controller.continueAfterReview,
                  ),
              ],
            ),
            // 640 to 1023 px: the side panel shows the picture, so no badge (it was
            // a second puzzle, tracker S2 #14).
            if (!isVideoStartCheckpoint && phoneBadge)
              Positioned(
                right: PictureBadge.margin,
                bottom: PictureBadge.margin,
                child: PictureBadge(
                  pieces: widget.controller.unlockedPictureCount,
                  unitIndex: widget.controller.unitIndex,
                  onTap: _openPicture,
                ),
              ),
            if (widget.controller.celebrationCount > 0)
              Positioned.fill(
                child: ConfettiShower(
                  key: ValueKey(widget.controller.celebrationCount),
                ),
              ),
          ],
        );
      },
    );
  }
}
