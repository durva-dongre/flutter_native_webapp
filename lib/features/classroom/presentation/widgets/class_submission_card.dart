import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'confetti_burst.dart';
import '../../../../shared/widgets/app_header.dart' show ActivityPointsCoin;
import '../../../../core/theme/app_breakpoints.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../l10n/l10n.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../shared/media/file_kind.dart';
import '../../../../shared/media/image_encoder.dart';
import '../ask_tap_launcher.dart';
import '../../../../shared/web/file_drop.dart';
import '../../../../shared/widgets/dashed_upload_box.dart';
import 'friends_made_row.dart';
import 'media_source_sheet.dart';
import 'submission_confirm_dialog.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_theme.dart';
import '../../models/class_chat_message_model.dart';
import '../../../../shared/text/first_name.dart';
import '../../models/submission_answer_model.dart';
import '../../providers/class_chat_controller.dart';
import 'activity_poster.dart';
import 'class_card_shell.dart';
import 'class_results_cards.dart' show ClassDoLaterButton;
import 'class_typing_indicator.dart';
import '../../../../shared/widgets/app_primary_button.dart';
import '../../../../shared/widgets/app_tonal_button.dart';

class ClassSubmissionCard extends StatefulWidget {
  const ClassSubmissionCard({
    super.key,
    required this.message,
    required this.controller,
  });

  final ClassChatMessage message;
  final ClassChatController controller;

  /// Tests replace this to drag and drop without a browser.
  @visibleForTesting
  static var dropListener = listenForFileDrop;

  @override
  State<ClassSubmissionCard> createState() => _ClassSubmissionCardState();
}

class _ClassSubmissionCardState extends State<ClassSubmissionCard> {
  final _textController = TextEditingController();
  final _picker = ImagePicker();

  String? _selectedEmoji;
  XFile? _pickedMedia;
  Uint8List? _pickedMediaBytes;
  bool _isVideoPick = false;
  bool _isPicking = false;
  bool _submitted = false;
  bool _pickError = false;

  /// A file is dragged over the page (desktop, Figma S-02).
  bool _dragOver = false;
  bool _confirmOpen = false;
  void Function()? _stopDropListener;

  /// The file is not a photo (or video): the red box of design M-S-05.
  bool _wrongFile = false;

  /// A photo or video task comes in parts, with TAP Buddy "writing" between them
  /// (Figma M-S-07 and M-S-09): 1 the task, 2 the "Add my work" box, 3 the
  /// "I'll do it later" button. Other kinds come at once.
  int _revealed = 3;
  Timer? _revealTimer;

  void _revealNext() {
    // "I'll do it later" comes 3 seconds after "Need help?" (product team,
    // 15 Dec). A zero pause (tests) stays zero.
    final pause = widget.controller.stepPause;
    final delay = _revealed == 2 && pause > Duration.zero
        ? const Duration(seconds: 3)
        : pause;
    _revealTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() => _revealed++);
      if (_revealed < 3) _revealNext();
    });
  }

  SubmissionKind get _kind => SubmissionKindResolver.fromSubTypes(
    widget.message.data['subTypes'] as String? ?? '',
  );

  /// The card takes a dropped file only while its "Add my work" box can be used.
  bool get _canTakeDrop =>
      mounted &&
      _isMediaKind(_kind) &&
      widget.controller.isAwaitingInput &&
      !_submitted &&
      !_isPicking &&
      !_confirmOpen &&
      _revealed >= 2 &&
      AppBreakpoints.isWide(context);

  void _onDragOver(bool over) {
    if (over && !_canTakeDrop) return;
    widget.controller.fileDragOver.value = over;
    if (mounted && _dragOver != over) setState(() => _dragOver = over);
  }

  Future<void> _onDropped(DroppedFile dropped) async {
    if (!_canTakeDrop) return;
    final kind = _kind;
    await _takeFile(
      XFile(dropped.url, name: dropped.name, mimeType: dropped.mimeType),
      allowVideo: kind != SubmissionKind.image,
      forceVideo: kind == SubmissionKind.video,
    );
  }

  @override
  void initState() {
    super.initState();
    _stopDropListener = ClassSubmissionCard.dropListener(
      onOver: _onDragOver,
      onDrop: _onDropped,
    );
    if (_isMediaKind(
      SubmissionKindResolver.fromSubTypes(
        widget.message.data['subTypes'] as String? ?? '',
      ),
    )) {
      _revealed = 1;
      _revealNext();
    }
    if (widget.message.data['autoPick'] == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final kind = SubmissionKindResolver.fromSubTypes(
          widget.message.data['subTypes'] as String? ?? '',
        );
        if (mounted &&
            _isMediaKind(kind) &&
            widget.controller.isAwaitingInput) {
          _chooseFile(
            allowVideo: kind != SubmissionKind.image,
            forceVideo: kind == SubmissionKind.video,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _stopDropListener?.call();
    if (_dragOver) widget.controller.fileDragOver.value = false;
    _revealTimer?.cancel();
    _textController.dispose();
    super.dispose();
  }

  void _markSubmitted() {
    setState(() => _submitted = true);
  }

  /// Sends the picked photo or video. The controller uploads it to the Worker.
  Future<void> _submitMedia({required bool isVideo}) async {
    final file = _pickedMedia;
    if (file == null) return;
    _markSubmitted();
    try {
      final bytes = _pickedMediaBytes ?? await file.readAsBytes();
      await widget.controller.submitAssignmentAnswer(
        isVideo
            ? SubmissionAnswer.video(file.path, bytes: bytes)
            : SubmissionAnswer.image(file.path, bytes: bytes),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitted = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.classFileReadFailed)));
    }
  }

  /// A smaller JPEG of the photo (at most 1600 on the long side), for the preview
  /// and for sending. A full camera photo can be too big to draw (black picture),
  /// so the browser makes it smaller first. If that fails, the original is used.
  // shortcut: the photo is made smaller twice (here, and again before the upload
  // to the type the slot asks for). A small loss of quality. Skip the second
  // step when the first already made the type the slot wants.
  Future<Uint8List> _shrink(Uint8List original) async {
    try {
      return await encodeImage(original, 'image/jpeg');
    } catch (_) {
      return original;
    }
  }

  bool _isRight(XFile file, {required bool video}) {
    final ok = isRightFile(
      mimeType: file.mimeType,
      name: file.name,
      video: video,
    );
    if (!ok && mounted) setState(() => _wrongFile = true);
    return ok;
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _isPicking = true;
      _pickError = false;
      _wrongFile = false;
    });
    try {
      // No quality setting here: the picker would re-draw the photo on a canvas, and
      // a big camera photo comes back blank (QA). The app shrinks it itself.
      final file = await _picker.pickImage(source: source);
      if (file != null) {
        if (!_isRight(file, video: false)) return;
        final bytes = await _shrink(await file.readAsBytes());
        if (!mounted) return;
        setState(() {
          _pickedMedia = file;
          _pickedMediaBytes = bytes;
          _isVideoPick = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _pickError = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.classFileAccessFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    setState(() {
      _isPicking = true;
      _pickError = false;
      _wrongFile = false;
    });
    try {
      final file = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 60),
      );
      if (file != null) {
        if (!_isRight(file, video: true)) return;
        if (!mounted) return;
        setState(() {
          _pickedMedia = file;
          _pickedMediaBytes = null;
          _isVideoPick = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _pickError = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.classFileAccessFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  /// A photo or a video (the activity accepts both): one chooser for both.
  Future<void> _pickPhotoOrVideo() async {
    setState(() {
      _isPicking = true;
      _pickError = false;
      _wrongFile = false;
    });
    try {
      final file = await _picker.pickMedia();
      if (file != null) {
        final video = isRightFile(
          mimeType: file.mimeType,
          name: file.name,
          video: true,
        );
        if (!video && !_isRight(file, video: false)) return;
        final bytes = video ? null : await _shrink(await file.readAsBytes());
        if (!mounted) return;
        setState(() {
          _pickedMedia = file;
          _pickedMediaBytes = bytes;
          _isVideoPick = video;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _pickError = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.classFileAccessFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  /// Opens the phone's own chooser (design M-S-02: "Choose an action" with
  /// Camera, Photos and Files). On the web a file input makes the phone draw it,
  /// so the app has no source sheet of its own.
  Future<void> _chooseFile({
    required bool allowVideo,
    bool forceVideo = false,
  }) async {
    final before = _pickedMedia;
    // A phone asks first: the WhatsApp browser opens the photo picker and has
    // no camera entry. A laptop opens its file dialog at once.
    var source = MediaSource.library;
    if (usesSourceSheet(defaultTargetPlatform)) {
      final choice = await showModalBottomSheet<MediaSource>(
        context: context,
        backgroundColor: const Color(0xFFF4F4F7),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) =>
            MediaSourceSheet(allowPhoto: !forceVideo, allowVideo: allowVideo),
      );
      if (choice == null) return;
      source = choice;
    }
    switch (source) {
      case MediaSource.camera:
        await _pickImage(ImageSource.camera);
      case MediaSource.video:
        await _pickVideo(ImageSource.camera);
      case MediaSource.library when forceVideo:
        await _pickVideo(ImageSource.gallery);
      case MediaSource.library when allowVideo:
        await _pickPhotoOrVideo();
      case MediaSource.library:
        await _pickImage(ImageSource.gallery);
    }
    await _previewPicked(
      before,
      allowVideo: allowVideo,
      forceVideo: forceVideo,
    );
  }

  /// A file dropped on the page (desktop, Figma S-02): the same checks and the
  /// same preview as a file from the chooser.
  Future<void> _takeFile(
    XFile file, {
    required bool allowVideo,
    required bool forceVideo,
  }) async {
    final before = _pickedMedia;
    setState(() {
      _isPicking = true;
      _pickError = false;
      _wrongFile = false;
    });
    try {
      var video = forceVideo;
      if (!forceVideo && allowVideo) {
        video = isRightFile(
          mimeType: file.mimeType,
          name: file.name,
          video: true,
        );
      }
      if (!_isRight(file, video: video)) return;
      final bytes = video ? null : await _shrink(await file.readAsBytes());
      if (!mounted) return;
      setState(() {
        _pickedMedia = file;
        _pickedMediaBytes = bytes;
        _isVideoPick = video;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _pickError = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.classFileAccessFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
    await _previewPicked(
      before,
      allowVideo: allowVideo,
      forceVideo: forceVideo,
    );
  }

  Future<void> _previewPicked(
    XFile? before, {
    required bool allowVideo,
    required bool forceVideo,
  }) async {
    // Design M-S-03: look at the new file before it is sent.
    if (mounted && _pickedMedia != null && !identical(_pickedMedia, before)) {
      // Send and Change return true. A close (X, the scrim, Back) drops the file:
      // it was never sent, so "Add my work" must ask for a file again.
      _confirmOpen = true;
      final keep = await showDialog<bool>(
        context: context,
        builder: (dialog) => _confirmFrame(
          SubmissionConfirmDialog(
            wide: AppBreakpoints.isWide(dialog),
            title: widget.controller.unitName,
            onClose: () => Navigator.pop(dialog),
            bytes: _pickedMediaBytes,
            isVideo: _isVideoPick,
            onSend: () {
              Navigator.pop(dialog, true);
              _submitMedia(isVideo: _isVideoPick);
            },
            onChange: () {
              Navigator.pop(dialog, true);
              _chooseFile(allowVideo: allowVideo, forceVideo: forceVideo);
            },
          ),
        ),
      );
      _confirmOpen = false;
      if (keep != true && mounted) {
        setState(() {
          _pickedMedia = null;
          _pickedMediaBytes = null;
          _isVideoPick = false;
        });
      }
    }
  }

  /// Desktop (Figma S-03): a centred 720 dialog over a scrim. Phone: full screen.
  Widget _confirmFrame(Widget child) => Builder(
    builder: (context) => AppBreakpoints.isWide(context)
        ? Dialog(
            backgroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: child,
            ),
          )
        : Dialog.fullscreen(child: child),
  );

  @override
  Widget build(BuildContext context) {
    final guidedText = widget.message.data['guidedText'] as String?;
    final unguidedText = widget.message.data['unguidedText'] as String? ?? '';
    final validCriteria = widget.message.data['validCriteria'] as String?;
    final subTypes = widget.message.data['subTypes'] as String? ?? '';
    final kind = SubmissionKindResolver.fromSubTypes(subTypes);
    final stepNumber = widget.message.data['stepNumber'] as int?;
    final stepTotal = widget.message.data['stepTotal'] as int?;
    final isAwaiting = widget.controller.isAwaitingInput;
    final canInteract = isAwaiting && !_submitted;

    final wide = AppBreakpoints.isWide(context);
    final shell = ClassCardShell(
      wide: wide,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Figma S-01: "TODAY'S ACTIVITY" first, then the kind.
              if (wide && _isMediaKind(kind))
                _SubmissionChip(
                  label: context.l10n.classTodaysActivity,
                  wide: true,
                  foregroundColor: const Color(0xFF3E3EA8),
                ),
              _SubmissionChip(label: _kindLabel(kind), wide: wide),
              // The design (M-S-01) has only the kind chip. "Step 1/1" says
              // nothing, so it shows only when there are several steps.
              if (stepNumber != null && stepTotal != null && stepTotal > 1)
                _SubmissionChip(
                  label: context.l10n.classStep(stepNumber, stepTotal),
                ),
            ],
          ),
          SizedBox(height: wide ? 16 : 12),
          _ExamplePreview(
            wide: wide,
            hasMedia: _pickedMedia != null,
            isVideo: _isVideoPick,
            mediaBytes: _pickedMediaBytes,
            onTap: canInteract && _isMediaKind(kind)
                ? () => _chooseFile(
                    allowVideo: kind != SubmissionKind.image,
                    forceVideo: kind == SubmissionKind.video,
                  )
                : _showSubmissionHelpDialog,
          ),
          SizedBox(height: wide ? 16 : 14),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 0),
            child: Text(
              guidedText?.isNotEmpty == true ? guidedText! : unguidedText,
              style: AppText.heading(),
            ),
          ),
          if (unguidedText.isNotEmpty && guidedText?.isNotEmpty == true) ...[
            const SizedBox(height: 6),
            Text(
              unguidedText,
              style: GoogleFonts.inter(
                fontSize: 12,
                height: 1.35,
                color: AppTheme.subheadingColor,
              ),
            ),
          ],
          if (validCriteria?.isNotEmpty == true) ...[
            const SizedBox(height: 10),
            Text(
              context.l10n.classWillCheck(validCriteria!),
              style: GoogleFonts.inter(
                fontSize: 11,
                height: 1.35,
                color: AppTheme.subheadingColor,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          if (_isMediaKind(kind)) ...[
            // Design M-S-01 and M-S-04: the real work of the others is in the
            // Gallery (R-85).
            Padding(
              padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 0),
              child: ClassFriendsMade(wide: wide),
            ),
            const SizedBox(height: 12),
          ],
          if (_showFriendExamples(kind)) ...[
            Text(
              _friendLabel(kind),
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppTheme.subheadingColor,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_pickError)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1EF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF3C4BE)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: AppTheme.dangerText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.l10n.classFileLoadFailed,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppTheme.dangerText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (!_isMediaKind(kind)) _buildInputForKind(kind, canInteract),
        ],
      ),
    );
    if (!_isMediaKind(kind)) return shell;
    // Figma: the box and the button are their own items under the task card.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        shell,
        if (wide) const SizedBox(height: 16),
        _buildInputForKind(kind, canInteract),
      ],
    );
  }

  Widget _buildInputForKind(SubmissionKind kind, bool canInteract) {
    switch (kind) {
      case SubmissionKind.emoji:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: ['👍', '👎', '😊', '😕', '💪', '🤔'].map((emoji) {
                final selected = _selectedEmoji == emoji;
                return InkWell(
                  onTap: canInteract
                      ? () => setState(() => _selectedEmoji = emoji)
                      : null,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.mutedLavender
                          : AppTheme.classroomMessageSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            _submitRow(
              onPressed: (canInteract && _selectedEmoji != null)
                  ? () {
                      widget.controller.submitAssignmentAnswer(
                        SubmissionAnswer.emoji(_selectedEmoji!),
                      );
                      _markSubmitted();
                    }
                  : null,
            ),
          ],
        );

      case SubmissionKind.text:
        return _textSubmissionInput(
          canInteract: canInteract,
          hintText: context.l10n.classHintText,
          onSubmit: () {
            if (_textController.text.trim().isEmpty) return;
            widget.controller.submitAssignmentAnswer(
              SubmissionAnswer.text(_textController.text.trim()),
            );
            _markSubmitted();
          },
        );

      case SubmissionKind.textAudio:
      case SubmissionKind.audio:
        return _textSubmissionInput(
          canInteract: canInteract,
          hintText: context.l10n.classHintAudio,
          onSubmit: () {
            if (_textController.text.trim().isEmpty) return;
            widget.controller.submitAssignmentAnswer(
              SubmissionAnswer.audioTranscript(_textController.text.trim()),
            );
            _markSubmitted();
          },
        );

      case SubmissionKind.image:
        return _buildMediaPicker(
          canInteract: canInteract,
          allowVideo: false,
          onSubmit: () => _submitMedia(isVideo: false),
        );

      case SubmissionKind.video:
        return _buildMediaPicker(
          canInteract: canInteract,
          allowVideo: true,
          forceVideo: true,
          onSubmit: () => _submitMedia(isVideo: true),
        );

      case SubmissionKind.imageVideo:
        return _buildMediaPicker(
          canInteract: canInteract,
          allowVideo: true,
          onSubmit: () => _submitMedia(isVideo: _isVideoPick),
        );
    }
  }

  Widget _textSubmissionInput({
    required bool canInteract,
    required String hintText,
    required VoidCallback onSubmit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _textController,
          enabled: canInteract,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: hintText,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _submitRow(onPressed: canInteract ? onSubmit : null),
      ],
    );
  }

  Widget _buildMediaPicker({
    required bool canInteract,
    required bool allowVideo,
    required VoidCallback onSubmit,
    bool forceVideo = false,
  }) {
    final wide = AppBreakpoints.isWide(context);
    final hasMedia = _pickedMedia != null;
    void openPicker() =>
        _chooseFile(allowVideo: allowVideo, forceVideo: forceVideo);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_revealed >= 2) ...[
          if (hasMedia) ...[
            InkWell(
              onTap: canInteract ? openPicker : null,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isVideoPick
                          ? Icons.videocam_outlined
                          : Icons.image_outlined,
                      color: AppTheme.buttonColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _pickedMedia!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(Icons.refresh_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Desktop: the box fills the column up to 800 (Figma S-01).
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 800 : double.infinity),
            child: SizedBox(
              width: double.infinity,
              child: wide && _dragOver
                  ? DropHereBox(label: context.l10n.classDropHere)
                  : DashedUploadBox(
                      error: _wrongFile,
                      wide: wide,
                      minHeight: wide && !_wrongFile ? 316 : 0,
                      child: Column(
                        children: [
                          if (_wrongFile)
                            wide
                                ? Container(
                                    width: 56,
                                    height: 56,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.warning_amber_rounded,
                                      size: 28,
                                      color: Color(0xFFD64B4B),
                                    ),
                                  )
                                : const Icon(
                                    Icons.warning_amber_rounded,
                                    size: 40,
                                    color: AppTheme.dangerText,
                                  )
                          else
                            const UploadBadge(),
                          const SizedBox(height: 12),
                          if (_wrongFile) ...[
                            Text(
                              forceVideo
                                  ? context.l10n.classNotAVideo
                                  : context.l10n.classNotAPhoto,
                              textAlign: TextAlign.center,
                              style: wide
                                  ? AppText.body(color: const Color(0xFFA33636))
                                  : GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.dangerText,
                                    ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (wide && !_wrongFile) ...[
                            // Figma S-01: "Drag your work here", then "or", then the button.
                            Text(
                              context.l10n.classDragYourWork,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 18,
                                height: 24 / 18,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.textColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.l10n.classOr,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                height: 20 / 14,
                                color: AppTheme.subheadingColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          // Figma S-01: the button fits its label (about 200 wide).
                          wide
                              ? UnconstrainedBox(
                                  child: AppPrimaryButton(
                                    label: _submitted
                                        ? context.l10n.classSent
                                        : hasMedia
                                        ? context.l10n.classShareSubmission
                                        : context.l10n.classAddMyWork,
                                    loading: _isPicking,
                                    desktop: wide,
                                    labelStyle: wide
                                        ? GoogleFonts.inter(
                                            fontSize: 18,
                                            height: 24 / 18,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.white,
                                          )
                                        : null,
                                    onPressed: !canInteract || _isPicking
                                        ? null
                                        : (hasMedia ? onSubmit : openPicker),
                                  ),
                                )
                              : AppPrimaryButton(
                                  label: _submitted
                                      ? context.l10n.classSent
                                      : hasMedia
                                      ? context.l10n.classShareSubmission
                                      : context.l10n.classAddMyWork,
                                  loading: _isPicking,
                                  desktop: wide,
                                  labelStyle: wide
                                      ? GoogleFonts.inter(
                                          fontSize: 18,
                                          height: 24 / 18,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                        )
                                      : null,
                                  onPressed: !canInteract || _isPicking
                                      ? null
                                      : (hasMedia ? onSubmit : openPicker),
                                ),
                          const SizedBox(height: 8),
                          Text(
                            forceVideo
                                ? context.l10n.classVideoNeeded
                                : allowVideo
                                ? context.l10n.classPhotoOrVideoNeeded
                                : context.l10n.classPhotoNeeded,
                            style: AppText.body(
                              color: AppTheme.subheadingColor,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          // Design M-S-05: "Need help?" is outside the box, like "I'll do it later".
          const SizedBox(height: 12),
          if (wide)
            // The "do it later" button comes under "Need help?" after the typing
            // pause (product team, 15 Dec), not beside it.
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTonalButton(
                  label: context.l10n.classNeedHelp,
                  onPressed: () => openAskTapFor(context, widget.controller),
                  height: 48,
                  desktop: true,
                ),
                if (_revealed >= 3 && canInteract && !_isPicking) ...[
                  const SizedBox(height: 12),
                  AppTonalButton(
                    label: context.l10n.classDoLater,
                    trailing: Icons.arrow_forward_rounded,
                    desktop: true,
                    onPressed: () {
                      widget.controller.postponeSubmission();
                      _markSubmitted();
                    },
                  ),
                ],
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: AppTonalButton(
                label: context.l10n.classNeedHelp,
                onPressed: () => openAskTapFor(context, widget.controller),
              ),
            ),
        ],
        if (_revealed >= 3 && !wide) ...[
          const SizedBox(height: 8),
          if (canInteract && !_isPicking)
            ClassDoLaterButton(
              onPressed: () {
                widget.controller.postponeSubmission();
                _markSubmitted();
              },
            ),
        ],
        // TAP Buddy "writes" until the last part comes up.
        if (_revealed < 3)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: ClassTypingIndicator(),
          ),
      ],
    );
  }

  Widget _submitRow({
    required VoidCallback? onPressed,
    String? primaryLabel,
    bool isLoading = false,
  }) => SubmitRow(
    label: _submitted
        ? context.l10n.classSent
        : (primaryLabel ?? context.l10n.classSubmit),
    isLoading: isLoading,
    onPressed: onPressed,
    onHelp: _showSubmissionHelpDialog,
  );

  bool _isMediaKind(SubmissionKind kind) =>
      kind == SubmissionKind.image ||
      kind == SubmissionKind.video ||
      kind == SubmissionKind.imageVideo;

  // The made-up "friends" rows are gone for photo and video: the Gallery shows
  // real work (R-85).
  bool _showFriendExamples(SubmissionKind kind) => kind == SubmissionKind.emoji;

  String _friendLabel(SubmissionKind kind) => switch (kind) {
    SubmissionKind.emoji => context.l10n.classFriendsSent,
    SubmissionKind.text ||
    SubmissionKind.textAudio ||
    SubmissionKind.audio => context.l10n.classFriendsSaid,
    _ => context.l10n.classSeeFriends,
  };

  String _kindLabel(SubmissionKind kind) => switch (kind) {
    SubmissionKind.emoji => context.l10n.classKindEmoji,
    SubmissionKind.text => context.l10n.classKindText,
    SubmissionKind.audio => context.l10n.classKindAudio,
    SubmissionKind.textAudio => context.l10n.classKindTextAudio,
    SubmissionKind.image => context.l10n.classKindPhoto,
    SubmissionKind.video => context.l10n.classKindVideo,
    SubmissionKind.imageVideo => context.l10n.classKindPhotoVideo,
  };

  Future<void> _showSubmissionHelpDialog() async {
    final guidedText = widget.message.data['guidedText'] as String?;
    final unguidedText = widget.message.data['unguidedText'] as String? ?? '';
    final validCriteria = widget.message.data['validCriteria'] as String?;
    final subTypes = widget.message.data['subTypes'] as String? ?? '';
    final kind = SubmissionKindResolver.fromSubTypes(subTypes);

    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: SubmissionHelpDialog(
            kindLabel: _kindLabel(kind),
            text: guidedText?.isNotEmpty == true ? guidedText! : unguidedText,
            validCriteria: validCriteria,
          ),
        ),
      ),
    );
  }
}

/// The content of "Submission Help". The chips wrap to a second line on a narrow
/// phone (they shared a row with the close X and ran past the edge), and the
/// whole content scrolls, so Continue can always be reached.
class SubmissionHelpDialog extends StatelessWidget {
  const SubmissionHelpDialog({
    super.key,
    required this.kindLabel,
    required this.text,
    required this.validCriteria,
  });

  final String kindLabel;
  final String text;
  final String? validCriteria;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SubmissionChip(
                      label: context.l10n.classTodaysActivity,
                      foregroundColor: AppTheme.buttonColor,
                    ),
                    _SubmissionChip(label: kindLabel),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(
              context.l10n.classHowToSubmit,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height: 220,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: const ActivityPoster(),
          ),
          const SizedBox(height: 14),
          Text(text, style: GoogleFonts.inter(fontSize: 14, height: 1.4)),
          if (validCriteria?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.classCheck(validCriteria!),
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppTheme.subheadingColor,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 18),
          AppPrimaryButton(
            label: context.l10n.buttonContinue,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class _SubmissionChip extends StatelessWidget {
  const _SubmissionChip({
    required this.label,
    this.foregroundColor = AppTheme.textColor,
    this.wide = false,
  });

  final String label;
  final Color foregroundColor;

  /// Figma S-01: 14/20 w500 capitals, padding 16/12.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: wide ? 10 : 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.dividerColor),
      ),
      child: Text(
        wide ? label.toUpperCase() : label,
        style: wide
            ? AppText.body(
                color: foregroundColor,
              ).copyWith(fontWeight: FontWeight.w500)
            : AppText.label(color: foregroundColor),
      ),
    );
  }
}

class _ExamplePreview extends StatelessWidget {
  const _ExamplePreview({
    required this.hasMedia,
    required this.isVideo,
    required this.mediaBytes,
    required this.onTap,
    this.wide = false,
  });

  /// Figma S-01: a 267 high card, grey, 12 padding, radius 20, a white 12 radius
  /// picture inside.
  final bool wide;
  final bool hasMedia;
  final bool isVideo;
  final Uint8List? mediaBytes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inner = _picture();
    if (!wide) return inner;
    return Container(
      key: const ValueKey('example-card'),
      width: double.infinity,
      height: 267,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEEEEF1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: inner,
    );
  }

  Widget _picture() {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(wide ? 12 : 14),
      child: Container(
        width: double.infinity,
        height: wide ? double.infinity : 190,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(wide ? 12 : 14),
          border: wide ? null : Border.all(color: AppTheme.borderColor),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(wide ? 12 : 13),
          child: hasMedia
              ? (isVideo
                    ? const Center(
                        child: Icon(
                          Icons.play_circle_fill_rounded,
                          size: 54,
                          color: AppTheme.buttonColor,
                        ),
                      )
                    : mediaBytes != null
                    ? Image.memory(
                        mediaBytes!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      )
                    : const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ))
              : const ActivityPoster(),
        ),
      ),
    );
  }
}

class ClassSubmissionReviewCard extends StatelessWidget {
  const ClassSubmissionReviewCard({required this.message, super.key});

  final ClassChatMessage message;

  @override
  Widget build(BuildContext context) {
    final feedback = message.data['feedback'] as String?;
    final score = message.data['score'] as int?;
    final passed = message.data['passed'] as bool?;
    final text = message.text ?? '';
    final failed = passed == false;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: failed ? const Color(0xFFFFF1EF) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: failed ? const Color(0xFFF3C4BE) : const Color(0xFFE0E2EA),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (failed) ...[
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: AppTheme.dangerText,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  text,
                  style: GoogleFonts.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: failed ? AppTheme.dangerText : AppTheme.textColor,
                  ),
                ),
              ),
              if (score != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: failed
                        ? const Color(0xFFF9D9D3)
                        : const Color(0xFFE7F7EE),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    context.l10n.classScore('$score'),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: failed
                          ? AppTheme.dangerText
                          : AppTheme.successText,
                    ),
                  ),
                ),
            ],
          ),
          if (feedback != null && feedback.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              feedback,
              style: GoogleFonts.inter(
                fontSize: 15,
                height: 1.45,
                color: failed ? AppTheme.dangerText : AppTheme.subheadingColor,
              ),
            ),
          ],
          if (failed) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.classNoSubmissionPoints,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.dangerText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The Congratulations card (design M-C19): the picture, "Congratulations
/// Aarav! 🥳", a "+25 points" pill and "You did a great job, champion!". There
/// is no button in it: the next bubble has the Continue.
class ClassSubmissionRewardCard extends StatelessWidget {
  const ClassSubmissionRewardCard({required this.message, super.key});

  final ClassChatMessage message;

  @override
  Widget build(BuildContext context) {
    final name = firstName(message.data['studentName'] as String? ?? '');
    final points = (message.data['points'] as num?)?.toInt() ?? 0;

    // Figma M-C19: 343 wide, confetti over the picture, a mascot box 128.6 x
    // 157.2, a Title, the points chip and a message, all in the middle.
    // Desktop (Figma C19): 480 wide, padding 24, radius 24, gap 12, a mascot box
    // 180 x 220, a 28/36 bold title, an 18/27 message, left in the column. A
    // wider chat column keeps the 480 card too (it was full width before).
    final wide = AppBreakpoints.isWide(context);
    final pad = wide ? 24.0 : 18.0;
    final gap = wide ? 12.0 : 8.0;
    final card = Container(
      key: const ValueKey('reward-card'),
      width: double.infinity,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(wide ? 24 : 20),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Stack(
        // The picture and the texts sit in the middle of the card; a Stack puts
        // them at the left by default (a wide card looked lopsided).
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: -pad,
            right: -pad,
            top: -pad,
            height: wide ? 200 : 143,
            child: const ConfettiBurst(),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: wide ? 180 : 128.625,
                height: wide ? 220 : 157.208,
                child: Image.asset(
                  'assets/class-screen/Skill Passport 1.png',
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(height: gap),
              Text(
                context.l10n.classCongratsName(name),
                textAlign: TextAlign.center,
                style: wide
                    ? AppText.title().copyWith(
                        fontSize: 28,
                        height: 36 / 28,
                        letterSpacing: -0.14,
                      )
                    : AppText.title(),
              ),
              SizedBox(height: gap),
              Container(
                padding: wide
                    ? const EdgeInsets.fromLTRB(10, 8, 16, 8)
                    : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFCEFD6), // Figma bg-warn-soft
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ActivityPointsCoin(size: wide ? 24 : 18),
                    SizedBox(width: wide ? 8 : 6),
                    Text(
                      context.l10n.classPointsPill(points),
                      style: wide
                          ? AppText.labelLarge(
                              color: const Color(0xFF9A5B00),
                            ).copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            )
                          : AppText.labelLarge(color: const Color(0xFF9A5B00)),
                    ),
                  ],
                ),
              ),
              SizedBox(height: gap),
              Text(
                context.l10n.classGreatJob,
                textAlign: TextAlign.center,
                style: wide
                    ? AppText.bodyLarge(
                        color: const Color(0xFF6E6E7A),
                      ).copyWith(fontSize: 18, height: 27 / 18)
                    : AppText.bodyLarge(color: const Color(0xFF6E6E7A)),
              ),
            ],
          ),
        ],
      ),
    );
    // 480 is the Figma desktop width; the phone card is 343, which is the
    // phone's full width, so only a wider column is held to 480.
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: card,
      ),
    );
  }
}

/// The main button gets the full width and its label stays on one line (it
/// shrinks if needed). "Submission Help" sits below it. Before, both shared one
/// row and a long label wrapped and was cut off.
class SubmitRow extends StatelessWidget {
  const SubmitRow({
    super.key,
    required this.label,
    required this.onPressed,
    required this.onHelp,
    this.isLoading = false,
  });

  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppPrimaryButton(
          label: label,
          loading: isLoading,
          onPressed: onPressed,
        ),
        TextButton(
          onPressed: onHelp,
          child: Text(
            context.l10n.classSubmissionHelp,
            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
