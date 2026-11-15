import 'package:flutter/material.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

/// The change shown when comparing two checks (decision AO, C2): the shared
/// `changeBetween` rule (same unit, same method, both dated), plus the
/// percentage of the earlier area. Null when the checks were measured
/// differently. The stored `sizeChangePct` (a scale-blind pixel ratio) is
/// never shown.
({double delta, double percent, bool approximate, bool calibrated})? comparisonChange(
  WoundImageModel earlier,
  WoundImageModel later,
) {
  final change = changeBetween(later, earlier);
  if (change == null) return null;
  final before = checkArea(earlier);
  if (before.value <= 0) return null;
  return (
    delta: change.delta,
    percent: change.delta / before.value * 100,
    approximate: change.approximate,
    calibrated: before.calibrated,
  );
}

/// "16 Sep vs 14 Oct 2026" (the year once when both share it).
String comparisonTitle(DateTime? earlier, DateTime? later) {
  if (earlier == null || later == null) return 'Comparison';
  final sameYear = earlier.toLocal().year == later.toLocal().year;
  return '${sameYear ? formatDayMonth(earlier) : formatDate(earlier)} vs ${formatDate(later)}';
}

/// The line shown when two checks can't be compared by area.
const String kMeasuredDifferentlyText = 'These checks were measured differently, so the change isn\'t shown.';

/// One saved comparison in a list (picker "Past comparisons", history).
/// The change is worked out from the two checks when they're loaded
/// ([checksByName]); otherwise no change is shown.
class PastComparisonRow extends StatelessWidget {
  const PastComparisonRow({
    super.key,
    required this.comparison,
    required this.checksByName,
    required this.onTap,
  });

  final WoundComparisonModel comparison;
  final Map<String, WoundImageModel> checksByName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = checksByName[comparison.woundAImageName];
    final b = checksByName[comparison.woundBImageName];
    final change = (a == null || b == null) ? null : comparisonChange(a, b);
    return ListRow(
      leading: const IconTile(icon: Icons.compare_arrows),
      title: comparisonTitle(comparison.previousDate ?? a?.createdAt, comparison.currentDate ?? b?.createdAt),
      footer: change == null
          ? null
          : AreaDeltaChip(
              delta: change.delta,
              unit: change.calibrated ? DeltaUnit.cm2 : DeltaUnit.px2,
              style: DeltaStyle.inline,
              approximate: change.approximate,
            ),
      onTap: onTap,
    );
  }
}
