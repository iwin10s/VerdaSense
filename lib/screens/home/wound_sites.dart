/// Wound-site grouping shared by Home and the Wounds tab
/// (component_inventory.md §8, Batch IA-1).
///
/// Pure Dart: no Flutter widgets, BLoCs or repositories. A "site" is the
/// check's `woundType`; checks without one are grouped under
/// [kDefaultWoundSite], as the app already did.
library;

import 'dart:ui' show Size;

import 'package:verdasense/measurement/measurement.dart';
import 'package:wound_repository/wound_repository.dart';

/// Site name used for checks saved without a wound type.
const String kDefaultWoundSite = 'Default Wound';

/// The site a check belongs to.
String woundSiteOf(WoundImageModel check) => check.woundType ?? kDefaultWoundSite;

/// How [kDefaultWoundSite] is shown to the patient (decision AI). Display
/// only: the stored value stays [kDefaultWoundSite].
const String kUnnamedWoundLabel = 'Unnamed wound';

/// The name to show for [site]: [kUnnamedWoundLabel] for checks saved
/// without a wound type, else the site as stored.
String woundSiteLabel(String site) =>
    site == kDefaultWoundSite ? kUnnamedWoundLabel : site;

/// Stable image-cache key for a check's photo (WoundThumbnail.cacheKey,
/// decision AG). Signed URLs change on every load; the stored filename is a
/// timestamp and wound photos are never re-uploaded, so this key never
/// points at a different image.
String woundImageCacheKey(WoundImageModel check) =>
    '${check.userId}/${check.originalImageName}';

/// One wound site and its checks.
class WoundSiteSummary {
  const WoundSiteSummary({
    required this.site,
    required this.checks,
    required this.latestArea,
    required this.previousComparableCheck,
    required this.areaDelta,
    required this.areaSeries,
    this.deltaApproximate = true,
    this.trend = MeasuredAreaTrend.notEnoughData,
  });

  /// The wound type, or [kDefaultWoundSite].
  final String site;

  /// All checks for this site, newest first. Never empty.
  final List<WoundImageModel> checks;

  /// Box area of the latest check (cm² when calibrated, else px²).
  final WoundArea latestArea;

  /// The newest earlier check measured the same way as the latest one
  /// (both calibrated, or both uncalibrated), or null when there is none.
  /// It is the baseline of [areaDelta] (the "since" date).
  final WoundImageModel? previousComparableCheck;

  /// `latestArea - area(previousComparableCheck)`, in the latest check's
  /// unit. Null when there is no comparable earlier check, so a cm² value is
  /// never compared with a px² one.
  final double? areaDelta;

  /// True when [areaDelta] is box-based (shown "approx."): mask area is used
  /// only when both checks have it (same-method rule, decision AL).
  final bool deltaApproximate;

  /// Each comparable check's own shown area (mask or box), oldest first,
  /// ending with [latestArea]. For the sparkline, which breaks the line
  /// where [WoundArea.source] changes (decision AL).
  final List<WoundArea> areaSeries;

  /// The measured area trend (area_trend_rules.dart). Provided from T-c,
  /// shown from Batch 6.
  final MeasuredAreaTrend trend;

  WoundImageModel get latestCheck => checks.first;

  int get checkCount => checks.length;
}

/// The area shown for one check: mask area when it has the AI outline
/// (`tissue_composition.total_pixels`) and a scale, otherwise box area
/// (decision R). Every screen shows this same value for a check (AL).
WoundArea checkArea(WoundImageModel check) => checkWoundArea(
      boxes: _boxSizes(check),
      pixelsPerCm: check.pixelsPerCm,
      maskPixels: check.tissueComposition?.totalPixels,
    );

/// Box area of one check (for same-method comparisons).
WoundArea checkBoxArea(WoundImageModel check) => boxArea(_boxSizes(check), check.pixelsPerCm);

/// The rule's input for one check.
AreaPoint areaPointOf(WoundImageModel check) => AreaPoint(
      at: check.createdAt,
      box: checkBoxArea(check),
      mask: maskArea(check.tissueComposition?.totalPixels, check.pixelsPerCm),
    );

/// Area trend of [checks] (one wound).
MeasuredAreaTrend areaTrendOf(Iterable<WoundImageModel> checks) =>
    measuredAreaTrend([for (final c in checks) areaPointOf(c)]);

/// Consecutive runs of [areas] measured the same way (indexes). A chart
/// draws one line per run, so box and mask values are never joined
/// (decision AL).
List<List<int>> sameSourceRuns(List<WoundArea> areas) {
  final runs = <List<int>>[];
  for (var i = 0; i < areas.length; i++) {
    if (i == 0 || areas[i].source != areas[i - 1].source) runs.add([]);
    runs.last.add(i);
  }
  return runs;
}

/// Wound history's area text for [area], in that screen's interim format
/// (2 decimals) until Batch 6: "approx. 18.40 cm²", "12.31 cm²",
/// "Area: approx. 1240 px² (uncalibrated)".
String historyAreaLabel(WoundArea area) {
  final approx = area.approximate ? 'approx. ' : '';
  return area.calibrated
      ? '$approx${area.value.toStringAsFixed(2)} cm²'
      : 'Area: $approx${area.value.toStringAsFixed(0)} px² (uncalibrated)';
}

Iterable<Size> _boxSizes(WoundImageModel check) =>
    check.boxes.map((b) => Size(b.width, b.height));

/// Groups [checks] by site. Sites are ordered by their latest check, newest
/// first (ties by site name); checks without a date sort last.
List<WoundSiteSummary> groupWoundSites(List<WoundImageModel> checks) {
  final bySite = <String, List<WoundImageModel>>{};
  for (final check in checks) {
    bySite.putIfAbsent(woundSiteOf(check), () => []).add(check);
  }

  final summaries = [
    for (final entry in bySite.entries) _summarise(entry.key, entry.value),
  ];
  summaries.sort((a, b) {
    final byDate = _newestFirst(a.latestCheck, b.latestCheck);
    return byDate != 0 ? byDate : a.site.compareTo(b.site);
  });
  return summaries;
}

WoundSiteSummary _summarise(String site, List<WoundImageModel> siteChecks) {
  final checks = [...siteChecks]..sort(_newestFirst);
  final latestArea = checkArea(checks.first);

  WoundImageModel? previous;
  WoundArea? previousArea;
  final series = <WoundArea>[latestArea];
  for (final check in checks.skip(1)) {
    final area = checkArea(check);
    if (area.calibrated != latestArea.calibrated) continue;
    series.add(area);
    if (previous == null) {
      previous = check;
      previousArea = area;
    }
  }

  // Same-method change: mask − mask when both checks have mask area,
  // otherwise box − box (shown "approx."). Never mask against box.
  double? delta;
  var deltaApproximate = true;
  if (previous != null && previousArea != null) {
    final bothMask = latestArea.source == AreaSource.mask && previousArea.source == AreaSource.mask;
    if (bothMask) {
      delta = latestArea.value - previousArea.value;
      deltaApproximate = false;
    } else {
      delta = checkBoxArea(checks.first).value - checkBoxArea(previous).value;
    }
  }

  return WoundSiteSummary(
    site: site,
    checks: List.unmodifiable(checks),
    latestArea: latestArea,
    previousComparableCheck: previous,
    areaDelta: delta,
    deltaApproximate: deltaApproximate,
    areaSeries: List.unmodifiable(series.reversed),
    trend: areaTrendOf(checks),
  );
}

/// Newest first; checks without a date after dated ones.
int _newestFirst(WoundImageModel a, WoundImageModel b) {
  final da = a.createdAt;
  final db = b.createdAt;
  if (da == null && db == null) return 0;
  if (da == null) return 1;
  if (db == null) return -1;
  return db.compareTo(da);
}
