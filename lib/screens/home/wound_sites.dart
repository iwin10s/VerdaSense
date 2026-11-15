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

  /// Areas of the checks measured the same way as the latest one, oldest
  /// first, ending with [latestArea]. For the sparkline.
  final List<WoundArea> areaSeries;

  WoundImageModel get latestCheck => checks.first;

  int get checkCount => checks.length;
}

/// Box area of one check, via `boxArea` in `lib/measurement/`.
WoundArea checkArea(WoundImageModel check) => boxArea(
      check.boxes.map((b) => Size(b.width, b.height)),
      check.pixelsPerCm,
    );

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

  return WoundSiteSummary(
    site: site,
    checks: List.unmodifiable(checks),
    latestArea: latestArea,
    previousComparableCheck: previous,
    areaDelta: previousArea == null ? null : latestArea.value - previousArea.value,
    areaSeries: List.unmodifiable(series.reversed),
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
