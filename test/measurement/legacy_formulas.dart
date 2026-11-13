// Verbatim copies of the measurement code as it was BEFORE Batch T-a
// (commit 3f8ecec), used only by the equivalence tests to prove the
// extraction into lib/measurement/ is behaviour-identical.
// Do not "fix" anything here.

import 'dart:ui';

/// reference_object.dart LayoutBuilder (fitted size + baseScale).
({double fittedWidth, double fittedHeight, double baseScale}) legacyFit(
    double maxWidth, double maxHeight, double imgW, double imgH) {
  final imageAspectRatio = imgW / imgH;
  final screenAspectRatio = maxWidth / maxHeight;

  double fittedWidth, fittedHeight;
  if (screenAspectRatio > imageAspectRatio) {
    fittedHeight = maxHeight;
    fittedWidth = fittedHeight * imageAspectRatio;
  } else {
    fittedWidth = maxWidth;
    fittedHeight = fittedWidth / imageAspectRatio;
  }

  final baseScale = fittedWidth / imgW;
  return (fittedWidth: fittedWidth, fittedHeight: fittedHeight, baseScale: baseScale);
}

/// reference_object.dart onPanStart / onPanUpdate.
Offset legacyToImagePixels(Offset local, double baseScale) =>
    Offset(local.dx / baseScale, local.dy / baseScale);

/// reference_object.dart _calculatePixelsPerCm.
double legacyPixelsPerCm(Offset start, Offset end, double realWorldCm) {
  final lineLength = (end - start).distance;
  return lineLength / realWorldCm;
}

/// UploadBloc.convertUiBoxesToOriginal.
List<Rect> legacyConvertUiBoxesToOriginal({
  required List<Rect> uiBoxes,
  required double uiWidth,
  required double uiHeight,
  required double imageWidth,
  required double imageHeight,
}) {
  final scale = (uiWidth / imageWidth).clamp(0.0, uiHeight / imageHeight);
  final displayWidth = imageWidth * scale;
  final displayHeight = imageHeight * scale;
  final dx = (uiWidth - displayWidth) / 2;
  final dy = (uiHeight - displayHeight) / 2;
  return uiBoxes.map((rect) {
    final realLeft = (rect.left - dx) / scale;
    final realTop = (rect.top - dy) / scale;
    final realRight = (rect.right - dx) / scale;
    final realBottom = (rect.bottom - dy) / scale;
    return Rect.fromLTRB(realLeft, realTop, realRight, realBottom);
  }).toList();
}

/// dashboard_screen.dart / wound_history_screen.dart _calculateArea, with the
/// WoundImageModel fields passed in directly.
double legacyCalculateArea(List<Size> boxes, double? pixelsPerCm) {
  if (boxes.isEmpty) return 0;
  double totalPixelArea = 0;
  for (final box in boxes) {
    totalPixelArea += box.width * box.height;
  }
  if (pixelsPerCm != null && pixelsPerCm > 0) {
    final ppc = pixelsPerCm;
    return totalPixelArea / (ppc * ppc);
  }
  return totalPixelArea;
}
