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
/// The exact inverse of [uiBoxesToImage]: an image-pixel box (e.g. the CV
/// backend's YOLO suggestion, already in decoded-image pixels) to the UI
/// coordinates of the same `BoxFit.contain` layout, so it draws over the photo.
Rect imageBoxToUi({required Size uiSize, required Size imageSize, required Rect box}) {
  final scale = (uiSize.width / imageSize.width).clamp(0.0, uiSize.height / imageSize.height);
  final dx = (uiSize.width - imageSize.width * scale) / 2;
  final dy = (uiSize.height - imageSize.height * scale) / 2;
  return Rect.fromLTRB(
    box.left * scale + dx,
    box.top * scale + dy,
    box.right * scale + dx,
    box.bottom * scale + dy,
  );
}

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

/// Boxes narrower or shorter than this (in image pixels) after clamping are
/// dropped (decision AK).
const double kMinBoxSidePx = 1;

/// Clamps image-pixel [boxes] to the photo, `[0, W] × [0, H]` for
/// [imageSize], and drops boxes left under [kMinBoxSidePx] wide or tall
/// (Batch T-b, decision AK). Order is kept.
///
/// Separate from [uiBoxesToImage], which stays a pure conversion: callers
/// convert, then clamp.
List<Rect> clampBoxesToImage(List<Rect> boxes, Size imageSize) {
  final w = imageSize.width;
  final h = imageSize.height;
  final result = <Rect>[];
  for (final box in boxes) {
    final r = Rect.fromLTRB(
      box.left.clamp(0.0, w),
      box.top.clamp(0.0, h),
      box.right.clamp(0.0, w),
      box.bottom.clamp(0.0, h),
    );
    if (r.width >= kMinBoxSidePx && r.height >= kMinBoxSidePx) result.add(r);
  }
  return result;
}
