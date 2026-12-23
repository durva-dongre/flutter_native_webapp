import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// A file dropped on the page. [url] is a browser address that reads the file.
typedef DroppedFile = ({String name, String mimeType, String url});

/// Tells when a file is dragged over the page, and when one is dropped. Returns a
/// function that stops listening.
///
/// A file dropped where nothing takes it would open in the tab and leave the app,
/// so every file drop on the page is cancelled here, taken or not.
void Function() listenForFileDrop({
  required void Function(bool over) onOver,
  required void Function(DroppedFile file) onDrop,
}) {
  // dragenter and dragleave also fire for every child element: count them.
  var depth = 0;
  bool hasFiles(web.DragEvent e) =>
      e.dataTransfer?.types.toDart.any((t) => t.toDart == 'Files') ?? false;

  final enter = ((web.DragEvent e) {
    if (!hasFiles(e)) return;
    e.preventDefault();
    if (depth++ == 0) onOver(true);
  }).toJS;
  final over = ((web.DragEvent e) {
    if (!hasFiles(e)) return;
    e.preventDefault();
    e.dataTransfer?.dropEffect = 'copy';
  }).toJS;
  final leave = ((web.DragEvent e) {
    if (!hasFiles(e)) return;
    if (depth > 0 && --depth == 0) onOver(false);
  }).toJS;
  final drop = ((web.DragEvent e) {
    if (!hasFiles(e)) return;
    e.preventDefault();
    depth = 0;
    onOver(false);
    // One file: the activity asks for one photo or video.
    final file = e.dataTransfer?.files.item(0);
    if (file == null) return;
    onDrop((
      name: file.name,
      mimeType: file.type,
      url: web.URL.createObjectURL(file),
    ));
  }).toJS;

  web.document
    ..addEventListener('dragenter', enter)
    ..addEventListener('dragover', over)
    ..addEventListener('dragleave', leave)
    ..addEventListener('drop', drop);
  return () {
    web.document
      ..removeEventListener('dragenter', enter)
      ..removeEventListener('dragover', over)
      ..removeEventListener('dragleave', leave)
      ..removeEventListener('drop', drop);
  };
}
