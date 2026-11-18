/// Scale consistency check (decision AU). Pure Dart; not in lib/measurement
/// (which stays untouched): it decides whether to warn, it doesn't measure.
///
/// A photo taken at about the same distance of a similar wound gives about
/// the same mask pixel count. If the pixel count barely changed but the
/// scale (pixels per cm) jumped, the reference line is the likely cause, and
/// the area (which goes with the square of the scale) would be wrong.
library;

/// One check's scale and AI mask size.
class ScaleSample {
  const ScaleSample({this.pixelsPerCm, this.maskPixels});

  /// Null or ≤ 0 = no scale.
  final double? pixelsPerCm;

  /// `tissue_composition.total_pixels`; null or ≤ 0 = no AI mask count.
  final int? maskPixels;

  bool get usable => (pixelsPerCm ?? 0) > 0 && (maskPixels ?? 0) > 0;
}

/// Warn when the scale changed by more than this fraction…
const double kScaleChangeLimit = 0.40;

/// …while the mask pixel count stayed within this fraction (±15%).
const double kMaskPixelBand = 0.15;

/// Floating-point slack, so "exactly 40%" / "exactly ±15%" land on the
/// documented side of each limit.
const double _epsilon = 1e-9;

/// True when [current] should be warned about, compared with [previous]
/// (the most recent check of the same wound site). No warning without a
/// previous check, or when either lacks a scale or a mask pixel count.
bool scaleLooksInconsistent({required ScaleSample? previous, required ScaleSample current}) {
  if (previous == null || !previous.usable || !current.usable) return false;
  final scaleRatio = current.pixelsPerCm! / previous.pixelsPerCm!;
  final pixelRatio = current.maskPixels! / previous.maskPixels!;
  final scaleJumped = (scaleRatio - 1).abs() > kScaleChangeLimit + _epsilon;
  final pixelsSimilar =
      pixelRatio >= 1 - kMaskPixelBand - _epsilon && pixelRatio <= 1 + kMaskPixelBand + _epsilon;
  return scaleJumped && pixelsSimilar;
}
