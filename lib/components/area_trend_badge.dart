import 'package:flutter/material.dart';

import 'package:verdasense/components/status_chip.dart';

/// The measured direction of a wound's area over time (component_inventory.md
/// C15, decision AF). It describes what was measured, not healing.
///
/// BLoCs map the measurement result (MeasuredAreaTrend in lib/measurement,
/// Batch T-c) to this enum; components never import lib/measurement.
enum AreaTrend { decreasing, noClearChange, increasing, notEnoughData }

/// Pill showing an [AreaTrend] (C15). Shown on screens only once the T-c
/// rules supply the trend.
class AreaTrendBadge extends StatelessWidget {
  const AreaTrendBadge({super.key, required this.trend, this.size = ChipSize.md});

  final AreaTrend trend;
  final ChipSize size;

  static String labelFor(AreaTrend trend) => switch (trend) {
        AreaTrend.decreasing => 'Getting smaller',
        AreaTrend.noClearChange => 'No clear change',
        AreaTrend.increasing => 'Getting larger',
        AreaTrend.notEnoughData => 'Not enough checks yet',
      };

  @override
  Widget build(BuildContext context) {
    final (StatusTone tone, IconData icon) = switch (trend) {
      AreaTrend.decreasing => (StatusTone.success, Icons.trending_down),
      AreaTrend.noClearChange => (StatusTone.warning, Icons.trending_flat),
      AreaTrend.increasing => (StatusTone.danger, Icons.trending_up),
      AreaTrend.notEnoughData => (StatusTone.neutral, Icons.hourglass_empty),
    };
    return StatusChip(label: labelFor(trend), icon: icon, tone: tone, size: size);
  }
}
