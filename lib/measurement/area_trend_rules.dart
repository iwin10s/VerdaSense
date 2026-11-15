/// Area-trend rules (Batch T-c, decisions AF, R and AL).
///
/// Pure Dart. Hand-drawn boxes make check-to-check changes noisy, so the rule
/// never compares only the last two checks.
library;

import 'wound_area.dart';

/// The measured direction of a wound's area. BLoCs map it 1:1 to the
/// component's `AreaTrend`.
enum MeasuredAreaTrend { decreasing, noClearChange, increasing, notEnoughData }

// PROVISIONAL values (decided): tune against real data before release.
/// Earliest age of the baseline check before the latest one.
const Duration kAreaTrendLookbackMin = Duration(days: 14);

/// Latest age of the baseline check before the latest one.
const Duration kAreaTrendLookbackMax = Duration(days: 28);

/// Preferred baseline age: the check nearest this inside the window.
const Duration kAreaTrendTarget = Duration(days: 21);

/// Minimum span from the first to the latest check used.
const Duration kAreaTrendMinSpan = Duration(days: 14);

/// A change of at least this much smaller (fraction, 0.10 = 10%) is
/// "decreasing".
const double kAreaTrendDecreaseThreshold = 0.10;

/// A change of at least this much larger is "increasing".
const double kAreaTrendIncreaseThreshold = 0.10;

/// One check's areas for the rule.
class AreaPoint {
  const AreaPoint({required this.at, required this.box, this.mask});

  final DateTime? at;

  /// Box area (always available).
  final WoundArea box;

  /// Mask area, when the check has the AI outline and a scale.
  final WoundArea? mask;
}

/// The area trend of one wound from its checks (any order).
///
/// 1. Only calibrated (cm²), dated checks are used: px² is never compared.
/// 1b. **Only the latest run** (decision AN): the newest consecutive checks
///    measured the same way as the latest one (all mask, or all box) — the
///    same checks the sparkline draws and the change chip compares. After a
///    method change the trend starts again.
/// 2. Fewer than 2, or under [kAreaTrendMinSpan] from first to latest →
///    [MeasuredAreaTrend.notEnoughData].
/// 3. Main: latest vs the check 14–28 days before it nearest 21 days (tie →
///    the older one).
/// 4. Fallback, when no check is in that window: the last 3 checks, which
///    must span at least [kAreaTrendMinSpan] (else notEnoughData) and change
///    the same direction across both steps (else noClearChange). The
///    percentage is from the first of the three to the last.
/// 5. Same method follows from 1b: the run is all mask or all box, so mask
///    and box values are never mixed.
/// 6. ≤ −10% decreasing, ≥ +10% increasing, otherwise noClearChange. A
///    baseline of 0 → notEnoughData.
MeasuredAreaTrend measuredAreaTrend(List<AreaPoint> points) {
  final usable = [
    for (final p in points)
      if (p.at != null && p.box.calibrated) p,
  ]..sort((a, b) => a.at!.compareTo(b.at!));
  if (usable.isEmpty) return MeasuredAreaTrend.notEnoughData;

  // 1b. Keep only the latest run (same method as the latest check).
  final latestIsMask = usable.last.mask != null;
  var start = usable.length - 1;
  while (start > 0 && (usable[start - 1].mask != null) == latestIsMask) {
    start--;
  }
  usable.removeRange(0, start);

  if (usable.length < 2) return MeasuredAreaTrend.notEnoughData;
  final latest = usable.last;
  if (latest.at!.difference(usable.first.at!) < kAreaTrendMinSpan) {
    return MeasuredAreaTrend.notEnoughData;
  }

  // 3. Main comparison.
  AreaPoint? baseline;
  Duration? bestDistance;
  for (final p in usable.sublist(0, usable.length - 1)) {
    final age = latest.at!.difference(p.at!);
    if (age < kAreaTrendLookbackMin || age > kAreaTrendLookbackMax) continue;
    final distance = (age - kAreaTrendTarget).abs();
    // Strictly nearer wins; on a tie the earlier-sorted (older) check stays.
    if (bestDistance == null || distance < bestDistance) {
      baseline = p;
      bestDistance = distance;
    }
  }
  if (baseline != null) {
    final values = _sameMethod([baseline, latest]);
    return _classify(values.first, values.last);
  }

  // 4. Fallback: the last three checks.
  if (usable.length < 3) return MeasuredAreaTrend.notEnoughData;
  final last3 = usable.sublist(usable.length - 3);
  if (last3.last.at!.difference(last3.first.at!) < kAreaTrendMinSpan) {
    return MeasuredAreaTrend.notEnoughData;
  }
  final v = _sameMethod(last3);
  final step1 = v[1] - v[0];
  final step2 = v[2] - v[1];
  final sameDirection = (step1 < 0 && step2 < 0) || (step1 > 0 && step2 > 0);
  if (!sameDirection) return MeasuredAreaTrend.noClearChange;
  return _classify(v.first, v.last);
}

/// Mask values if every point has one, otherwise box values for all.
List<double> _sameMethod(List<AreaPoint> points) {
  final allMask = points.every((p) => p.mask != null);
  return [for (final p in points) allMask ? p.mask!.value : p.box.value];
}

MeasuredAreaTrend _classify(double from, double to) {
  if (from <= 0) return MeasuredAreaTrend.notEnoughData;
  final change = (to - from) / from;
  // Small epsilon so exactly ±10% (after floating-point maths) counts.
  const eps = 1e-9;
  if (change <= -kAreaTrendDecreaseThreshold + eps) return MeasuredAreaTrend.decreasing;
  if (change >= kAreaTrendIncreaseThreshold - eps) return MeasuredAreaTrend.increasing;
  return MeasuredAreaTrend.noClearChange;
}
