/// A file dropped on the page. [url] is a browser address that reads the file.
typedef DroppedFile = ({String name, String mimeType, String url});

/// Tells when a file is dragged over the page, and when one is dropped. Returns a
/// function that stops listening. Outside the browser nothing is dragged.
void Function() listenForFileDrop({
  required void Function(bool over) onOver,
  required void Function(DroppedFile file) onDrop,
}) => () {};
