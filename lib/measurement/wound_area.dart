import 'dart:ui' show Size;

/// How a [WoundArea] was measured (Batch T-c, decision AL). The component
/// layer has its own enum; BLoCs and screens map this to it.
enum AreaSource {
  /// The AI's wound outline: `total_pixels / pixelsPerCm²`. Tighter.
  mask,

  /// The boxes the patient drew. Always larger than the wound; shown as
  /// "approx.".
  box,
}

/// A wound area value, whether it is in cm² ([calibrated]) or px², and how
/// it was measured ([source]).
class WoundArea {
  const WoundArea({required this.value, required this.calibrated, this.source = AreaSource.box});

  /// cm² when [calibrated], otherwise px².
  final double value;

  /// True when a usable scale (pixelsPerCm > 0) was set.
  final bool calibrated;

  final AreaSource source;

  /// Box areas are approximate (decision R).
  bool get approximate => source == AreaSource.box;

  @override
  bool operator ==(Object other) =>
      other is WoundArea &&
      other.value == value &&
      other.calibrated == calibrated &&
      other.source == source;

  @override
  int get hashCode => Object.hash(value, calibrated, source);

  @override
  String toString() => 'WoundArea($value ${calibrated ? 'cm²' : 'px²'}, ${source.name})';
}

/// Mask wound area in cm²: [maskPixels] (the outline's pixel count,
/// `tissue_composition.total_pixels`) ÷ pixelsPerCm². Null without a
/// positive pixel count or a usable scale (Batch T-c, decision R).
WoundArea? maskArea(int? maskPixels, double? pixelsPerCm) {
  if (maskPixels == null || maskPixels <= 0) return null;
  if (pixelsPerCm == null || pixelsPerCm <= 0) return null;
  return WoundArea(
    value: maskPixels / (pixelsPerCm * pixelsPerCm),
    calibrated: true,
    source: AreaSource.mask,
  );
}

/// The area to show for one check: mask area when the AI outline and a
/// scale exist, otherwise the box area (decision R).
WoundArea checkWoundArea({
  required Iterable<Size> boxes,
  required double? pixelsPerCm,
  required int? maskPixels,
}) =>
    maskArea(maskPixels, pixelsPerCm) ?? boxArea(boxes, pixelsPerCm);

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
