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

/// Cache keys for a check's overlay (outline) and tissue-map images, built
/// from the stored file name (decision AO). They're written once when the
/// check is saved; **any feature that rewrites these files must change the
/// key**, or the old image keeps showing.
String woundOverlayCacheKey(WoundImageModel check) => '${woundImageCacheKey(check)}#overlay';
String woundTissueMapCacheKey(WoundImageModel check) => '${woundImageCacheKey(check)}#tissue';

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

  /// True when [areaDelta] is box-based (shown "approx."). [areaDelta] is
  /// null when the previous comparable check used a different method
  /// (decision AM).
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

/// The check has something to measure (a box or a mask). Without either,
/// [checkArea] is 0, which is shown as missing ("—"), not "0 cm²".
bool hasMeasuredArea(WoundImageModel check) =>
    check.boxes.isNotEmpty || (check.tissueComposition?.totalPixels ?? 0) > 0;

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

/// The change in shown area from [previous] to [latest], or null when the
/// two checks differ in unit (cm² / px²) or method (mask / box): never
/// mask − box, and no box − box fallback (decisions AL, AM). Also null when
/// either check is undated. The one rule for Home's change chip and
/// Progress's rows.
({double delta, bool approximate})? changeBetween(WoundImageModel latest, WoundImageModel previous) {
  // Undated checks are never compared, as either side.
  if (latest.createdAt == null || previous.createdAt == null) return null;
  final now = checkArea(latest);
  final before = checkArea(previous);
  if (now.calibrated != before.calibrated || now.source != before.source) return null;
  return (delta: now.value - before.value, approximate: now.approximate);
}

/// One check's values for a history row.
class CheckRow {
  const CheckRow({
    required this.check,
    required this.area,
    required this.delta,
    required this.deltaApproximate,
    required this.isBaseline,
    this.previous,
  });

  final WoundImageModel check;

  /// The check's own shown area (mask, or box shown "approx.").
  final WoundArea area;

  /// Change from the previous check in the same unit, via [changeBetween];
  /// null after a method change, for the baseline, or with no earlier check.
  final double? delta;
  final bool deltaApproximate;

  /// Only the wound's oldest **dated** check (decision AM).
  final bool isBaseline;

  /// The check [delta] is measured from (its date is the "since" date);
  /// null when there's no change.
  final WoundImageModel? previous;
}

/// Row values for one wound's [checks], **newest first**, undated checks
/// last. The oldest dated check is the baseline; the first check after a
/// method change, and any undated check, has neither a change nor
/// "Baseline" (decision AM).
List<CheckRow> checkRowsOf(List<WoundImageModel> checks) {
  final sorted = [...checks]..sort(_newestFirst);
  final dated = sorted.where((c) => c.createdAt != null).toList();
  final baseline = dated.isEmpty ? null : dated.last;
  return [
    for (var i = 0; i < sorted.length; i++)
      () {
        final check = sorted[i];
        final area = checkArea(check);
        final isBaseline = identical(check, baseline);
        // The previous dated check in the same unit (older = later in the list).
        WoundImageModel? previous;
        for (final older in sorted.skip(i + 1)) {
          if (older.createdAt != null && checkArea(older).calibrated == area.calibrated) {
            previous = older;
            break;
          }
        }
        final change = (isBaseline || previous == null) ? null : changeBetween(check, previous);
        return CheckRow(
          check: check,
          area: area,
          delta: change?.delta,
          deltaApproximate: change?.approximate ?? area.approximate,
          isBaseline: isBaseline,
          previous: change == null ? null : previous,
        );
      }(),
  ];
}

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
  final series = <WoundArea>[latestArea];
  for (final check in checks.skip(1)) {
    final area = checkArea(check);
    if (area.calibrated != latestArea.calibrated) continue;
    series.add(area);
    if (check.createdAt != null) previous ??= check;
  }

  final change = previous == null ? null : changeBetween(checks.first, previous);
  final delta = change?.delta;
  final deltaApproximate = change?.approximate ?? true;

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
