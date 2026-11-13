import 'dart:ui' show Size;

/// A wound area value and whether it is in cm² ([calibrated]) or px².
class WoundArea {
  const WoundArea({required this.value, required this.calibrated});

  /// cm² when [calibrated], otherwise px².
  final double value;

  /// True when a usable scale (pixelsPerCm > 0) was set.
  final bool calibrated;

  @override
  bool operator ==(Object other) =>
      other is WoundArea && other.value == value && other.calibrated == calibrated;

  @override
  int get hashCode => Object.hash(value, calibrated);

  @override
  String toString() => 'WoundArea($value ${calibrated ? 'cm²' : 'px²'})';
}

/// Bounding-box wound area: the sum of `width × height` of every box (in
/// original-image pixels), divided by `pixelsPerCm²` when a scale is set.
///
/// Extracted verbatim from the `_calculateArea` copies in dashboard_screen.dart
/// and wound_history_screen.dart (Batch T-a). Current behaviour, pinned by
/// test/measurement/wound_area_test.dart:
/// - no boxes → 0
/// - overlapping boxes are counted twice (backlog)
/// - pixelsPerCm null, 0 or negative → uncalibrated px²
WoundArea boxArea(Iterable<Size> boxes, double? pixelsPerCm) {
  final calibrated = pixelsPerCm != null && pixelsPerCm > 0;
  if (boxes.isEmpty) return WoundArea(value: 0, calibrated: calibrated);

  double totalPixelArea = 0;
  for (final box in boxes) {
    totalPixelArea += box.width * box.height;
  }
  if (calibrated) {
    final ppc = pixelsPerCm;
    return WoundArea(value: totalPixelArea / (ppc * ppc), calibrated: true);
  }
  return WoundArea(value: totalPixelArea, calibrated: false);
}
