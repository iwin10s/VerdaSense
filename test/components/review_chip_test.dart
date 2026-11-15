import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('reviewed with a name: "Reviewed · Dr. <name>", success + verified', (tester) async {
    await pumpComponent(
      tester,
      const ReviewChip(status: ReviewStatus.reviewed, doctorName: 'Tan Mei Ling'),
    );
    final chip = tester.widget<StatusChip>(find.byType(StatusChip));
    expect(chip.label, 'Reviewed · Dr. Tan Mei Ling');
    expect(chip.icon, Icons.verified);
    expect(chip.tone, StatusTone.success);
    expect(chip.size, ChipSize.sm);
  });

  testWidgets('reviewed without a name (null or blank): just "Reviewed"', (tester) async {
    for (final name in [null, '', '   ']) {
      await pumpComponent(tester, ReviewChip(status: ReviewStatus.reviewed, doctorName: name));
      expect(tester.widget<StatusChip>(find.byType(StatusChip)).label, 'Reviewed');
    }
  });

  testWidgets('awaiting review: warning + schedule icon, label not colour alone', (tester) async {
    await pumpComponent(tester, const ReviewChip(status: ReviewStatus.awaitingReview));
    final chip = tester.widget<StatusChip>(find.byType(StatusChip));
    expect(chip.label, 'Awaiting review');
    expect(chip.icon, Icons.schedule);
    expect(chip.tone, StatusTone.warning);
  });
}
