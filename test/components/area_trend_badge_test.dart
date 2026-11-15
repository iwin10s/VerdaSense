import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('each trend has measured wording, its own icon and tone', (tester) async {
    final expected = {
      AreaTrend.decreasing: ('Getting smaller', Icons.trending_down, StatusTone.success),
      AreaTrend.noClearChange: ('No clear change', Icons.trending_flat, StatusTone.warning),
      AreaTrend.increasing: ('Getting larger', Icons.trending_up, StatusTone.danger),
      AreaTrend.notEnoughData: ('Not enough checks yet', Icons.hourglass_empty, StatusTone.neutral),
    };
    for (final entry in expected.entries) {
      await pumpComponent(tester, AreaTrendBadge(trend: entry.key));
      final chip = tester.widget<StatusChip>(find.byType(StatusChip));
      expect((chip.label, chip.icon, chip.tone), entry.value, reason: '${entry.key}');
    }
  });

  testWidgets('never says "healing", "improving" or "worse"', (tester) async {
    for (final trend in AreaTrend.values) {
      final label = AreaTrendBadge.labelFor(trend).toLowerCase();
      expect(label, isNot(contains('heal')));
      expect(label, isNot(contains('improv')));
      expect(label, isNot(contains('worse')));
    }
  });
}
