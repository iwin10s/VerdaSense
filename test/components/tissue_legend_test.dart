import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('fixed labels; each row read once as label + value', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(
      tester,
      const SizedBox(width: 340, child: TissueLegend(granulation: 72, slough: 23, necrotic: 5)),
    );
    expect(TissueType.granulation.label, 'Healthy (granulation)');
    expect(TissueType.slough.label, 'Slough (yellow, soft)');
    expect(TissueType.necrotic.label, 'Dead tissue (necrotic)');
    expect(find.bySemanticsLabel(RegExp(r'Healthy \(granulation\)\n72%')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('without percentages (map key)', (tester) async {
    await pumpComponent(tester, const SizedBox(width: 340, child: TissueLegend(showPercentages: false)));
    expect(find.textContaining('%'), findsNothing);
    expect(find.text('Slough (yellow, soft)'), findsOneWidget);
  });

  testWidgets('value moves under the label at large text; labels wrap, no overflow', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(width: 328, child: TissueLegend(granulation: 72, slough: 23, necrotic: 5)),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    final label = tester.getRect(find.text('Healthy (granulation)'));
    final value = tester.getRect(find.text('72%'));
    expect(value.top, greaterThanOrEqualTo(label.bottom - 0.5));
  });
}
