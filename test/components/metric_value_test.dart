import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('mask area: number and unit, no approx. caption', (tester) async {
    await pumpComponent(tester,
        const MetricValue(value: 12.4, state: MeasurementState.calibrated, method: AreaMethod.mask));
    expect(find.textContaining('12.4'), findsOneWidget);
    expect(find.text(MetricValue.approxCaption), findsNothing);
  });

  testWidgets('box area: "Approx., from the box you drew" caption; spoken approximately',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester,
        const MetricValue(value: 18.4, state: MeasurementState.calibrated, method: AreaMethod.boundingBox));
    expect(find.text(MetricValue.approxCaption), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^approximately 18\.4 cm², from the box you drew')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('px² shows "No scale set"; missing shows — and "Not measured"', (tester) async {
    await pumpComponent(tester,
        const MetricValue(value: 1240, state: MeasurementState.uncalibrated, method: AreaMethod.boundingBox));
    expect(find.text(MetricValue.noScaleCaption), findsOneWidget);
    expect(find.text(MetricValue.approxCaption), findsOneWidget, reason: 'px² is always box-based');
    expect(find.textContaining('px²'), findsOneWidget);

    await pumpComponent(tester,
        const MetricValue(value: null, state: MeasurementState.notAvailable, method: AreaMethod.mask));
    expect(find.textContaining(kMissingNumber), findsOneWidget);
    expect(find.text(MetricValue.notMeasuredCaption), findsOneWidget);
  });

  testWidgets('trailing chip beside the number, under it at text scale 2.0; chip keeps its label',
      (tester) async {
    final handle = tester.ensureSemantics();
    const widget = MetricValue(
      value: 18.4,
      state: MeasurementState.calibrated,
      method: AreaMethod.boundingBox,
      trailing: AreaDeltaChip(delta: -2.1, approximate: true),
    );
    await pumpComponent(tester, const SizedBox(width: 360, child: widget));
    expect(find.byType(Wrap), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Area approximately 2.1 cm² smaller')), findsOneWidget);

    await pumpComponent(tester, const SizedBox(width: 360, child: widget), width: 360, textScale: 2.0);
    expect(find.byType(Wrap), findsNothing, reason: 'chip under the number');
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('loading placeholder', (tester) async {
    await pumpComponent(tester,
        const MetricValue(value: null, state: MeasurementState.calibrated, method: AreaMethod.mask, loading: true));
    expect(find.bySemanticsLabel('Loading wound area'), findsOneWidget);
  });
}
