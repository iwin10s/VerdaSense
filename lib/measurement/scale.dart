import 'dart:ui' show Offset, Size;

/// Scale maths for the reference-object (calibration) step.
///
/// Extracted verbatim from ReferenceObjectScreen (Batch T-a). The operations
/// and their order are unchanged so results are bit-identical; see
/// test/measurement/scale_test.dart.

/// Size of an image of [image] proportions fitted inside [area] while keeping
/// its aspect ratio (height-limited when the area is relatively wider than the
/// image, width-limited otherwise).
Size containFit(Size area, Size image) {
  final imageAspectRatio = image.width / image.height;
  final screenAspectRatio = area.width / area.height;

  double fittedWidth, fittedHeight;
  if (screenAspectRatio > imageAspectRatio) {
    fittedHeight = area.height;
    fittedWidth = fittedHeight * imageAspectRatio;
  } else {
    fittedWidth = area.width;
    fittedHeight = fittedWidth / imageAspectRatio;
  }
  return Size(fittedWidth, fittedHeight);
}

/// Screen pixels per original-image pixel for a [fitted] image.
double baseScaleFor(Size fitted, Size image) => fitted.width / image.width;

/// Converts a point on the fitted (unzoomed) image to original-image pixels.
Offset toImagePixels(Offset local, double baseScale) =>
    Offset(local.dx / baseScale, local.dy / baseScale);

/// Pixels per centimetre from a reference line drawn in original-image pixels.
///
/// Raw function: no input validation. A zero-length line gives 0 and
/// `realWorldCm == 0` gives infinity; callers (the length dialog) only pass
/// lengths > 0.
double pixelsPerCm(Offset start, Offset end, double realWorldCm) {
  final lineLength = (end - start).distance;
  return lineLength / realWorldCm;
}
