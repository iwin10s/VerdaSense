import 'package:flutter/widgets.dart' show Widget;
import 'package:verdasense/components/components.dart';
import 'package:verdasense/measurement/measurement.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

/// Measurement layer → component enums, in **one place** (decision AM),
/// shared by the screen-level widgets of Home, Progress and the check view
/// (lib/screens/shared/: used by more than one feature).
/// Not in a BLoC and not in lib/components/.

/// The standard AI caption under measured areas (Home and Progress).
const String kAiMeasuredCaption = "Measured by AI. Ask your clinic if you're unsure.";

AreaMethod areaMethodOf(WoundArea area) =>
    area.source == AreaSource.mask ? AreaMethod.mask : AreaMethod.boundingBox;

MeasurementState measurementStateOf(WoundArea area) =>
    area.calibrated ? MeasurementState.calibrated : MeasurementState.uncalibrated;

AreaTrend areaTrendFor(MeasuredAreaTrend trend) => switch (trend) {
      MeasuredAreaTrend.decreasing => AreaTrend.decreasing,
      MeasuredAreaTrend.noClearChange => AreaTrend.noClearChange,
      MeasuredAreaTrend.increasing => AreaTrend.increasing,
      MeasuredAreaTrend.notEnoughData => AreaTrend.notEnoughData,
    };

/// Chart points for one wound: its dated checks in the latest check's unit,
/// oldest first, each with its own shown value.
List<ChartPoint> chartPointsFor(WoundSiteSummary site) {
  final calibrated = site.latestArea.calibrated;
  final points = <ChartPoint>[];
  for (final check in site.checks.reversed) {
    final at = check.createdAt;
    if (at == null) continue;
    final area = checkArea(check);
    if (area.calibrated != calibrated) continue;
    points.add(ChartPoint(date: at, value: area.value, approximate: area.approximate));
  }
  return points;
}

/// A [MetricValue] for one check's own shown area.
MetricValue metricValueFor(WoundImageModel check, {Widget? trailing}) {
  final area = checkArea(check);
  return MetricValue(
    value: area.value,
    state: measurementStateOf(area),
    method: areaMethodOf(area),
    trailing: trailing,
  );
}
