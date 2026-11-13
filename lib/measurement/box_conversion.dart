import 'dart:ui' show Rect, Size;

/// Converts bounding boxes drawn in UI coordinates over an image shown with
/// `BoxFit.contain` (centred, letterboxed) back to original-image pixels.
///
/// [uiSize] is the size of the area the image is laid out in (the whole
/// BoundingBoxScreen body); [imageSize] is the decoded image size.
///
/// Extracted verbatim from UploadBloc.convertUiBoxesToOriginal (Batch T-a):
/// boxes are NOT clamped, so a box drawn in the letterbox band converts to
/// negative or past-the-edge coordinates (component_inventory.md §7a risk 1).
List<Rect> uiBoxesToImage({
  required Size uiSize,
  required Size imageSize,
  required List<Rect> boxes,
}) {
  final uiWidth = uiSize.width;
  final uiHeight = uiSize.height;
  final imageWidth = imageSize.width;
  final imageHeight = imageSize.height;

  // Compute scale used by BoxFit.contain
  final scale = (uiWidth / imageWidth).clamp(0.0, uiHeight / imageHeight);

  final displayWidth = imageWidth * scale;
  final displayHeight = imageHeight * scale;

  // Compute the letterboxing offset (centered)
  final dx = (uiWidth - displayWidth) / 2;
  final dy = (uiHeight - displayHeight) / 2;

  // Convert each Rect
  return boxes.map((rect) {
    final realLeft = (rect.left - dx) / scale;
    final realTop = (rect.top - dy) / scale;
    final realRight = (rect.right - dx) / scale;
    final realBottom = (rect.bottom - dy) / scale;

    return Rect.fromLTRB(realLeft, realTop, realRight, realBottom);
  }).toList();
}
