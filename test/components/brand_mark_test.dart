import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('shows VerdaSense, never HealingVision; reads as "VerdaSense"', (tester) async {
    final handle = tester.ensureSemantics();
    for (final layout in BrandMarkLayout.values) {
      await pumpComponent(tester, BrandMark(layout: layout, tagline: 'Wound Care Monitoring'));
      expect(find.text('VerdaSense'), findsOneWidget);
      expect(find.textContaining('HealingVision'), findsNothing);
      expect(find.textContaining('healingVision'), findsNothing);
      expect(find.bySemanticsLabel('VerdaSense'), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('logo is 64 stacked and 36 inline', (tester) async {
    await pumpComponent(tester, const BrandMark());
    expect(tester.getSize(find.byType(Image)), const Size.square(64));
    await pumpComponent(tester, const BrandMark(layout: BrandMarkLayout.inline));
    expect(tester.getSize(find.byType(Image)), const Size.square(36));
  });

  testWidgets('stacked shows the tagline as an uppercase overline; inline never does', (tester) async {
    await pumpComponent(tester, const BrandMark(tagline: 'Wound Care Monitoring'));
    expect(find.text('WOUND CARE MONITORING'), findsOneWidget);

    await pumpComponent(tester, const BrandMark(layout: BrandMarkLayout.inline, tagline: 'Wound Care AI'));
    expect(find.textContaining('WOUND CARE'), findsNothing);
    expect(find.textContaining('Wound Care'), findsNothing);
  });
}
