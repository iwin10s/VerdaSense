import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  final at = DateTime(2026, 10, 14, 10, 12);

  testWidgets('built on ListRow: date, time, area and change; one button, read once', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpComponent(
      tester,
      CheckListRow(
        capturedAt: at,
        area: 18.4,
        measurement: MeasurementState.calibrated,
        approximate: false,
        delta: -2.1,
        onTap: () => taps++,
      ),
    );
    expect(find.byType(ListRow), findsOneWidget);
    expect(find.text('14\u00A0Oct\u00A02026'), findsOneWidget);
    expect(find.text('10:12\u00A0AM'), findsOneWidget);
    expect(find.text('18.4 cm²'), findsOneWidget);
    expect(find.byType(AreaDeltaChip), findsOneWidget);
    final label = tester.getSemantics(find.byType(ListRow)).label;
    expect('14\u00A0Oct\u00A02026'.allMatches(label), hasLength(1), reason: label);
    await tester.tap(find.byType(CheckListRow));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('box area approx.; approximate change', (tester) async {
    await pumpComponent(
      tester,
      CheckListRow(
        capturedAt: at,
        area: 20.5,
        measurement: MeasurementState.calibrated,
        approximate: true,
        delta: -3,
        deltaApproximate: true,
        onTap: () {},
      ),
    );
    expect(find.text('approx. 20.5 cm²'), findsOneWidget);
    expect(tester.widget<AreaDeltaChip>(find.byType(AreaDeltaChip)).approximate, isTrue);
  });

  testWidgets('baseline: "Baseline", no change', (tester) async {
    await pumpComponent(
      tester,
      CheckListRow(
        capturedAt: at,
        area: 26,
        measurement: MeasurementState.calibrated,
        approximate: true,
        isBaseline: true,
        delta: -1,
        onTap: () {},
      ),
    );
    expect(find.text(CheckListRow.baselineLabel), findsOneWidget);
    expect(find.byType(AreaDeltaChip), findsNothing);
  });

  testWidgets('first check after a method change: no change and no Baseline', (tester) async {
    await pumpComponent(
      tester,
      CheckListRow(
        capturedAt: at,
        area: 14.2,
        measurement: MeasurementState.calibrated,
        approximate: false,
        onTap: () {},
      ),
    );
    expect(find.byType(AreaDeltaChip), findsNothing);
    expect(find.text(CheckListRow.baselineLabel), findsNothing);
  });

  testWidgets('review chip in the footer; px²; not measured', (tester) async {
    await pumpComponent(
      tester,
      CheckListRow(
        capturedAt: at,
        area: 1240,
        measurement: MeasurementState.uncalibrated,
        approximate: true,
        review: ReviewStatus.awaitingReview,
        onTap: () {},
      ),
    );
    expect(find.byType(ReviewChip), findsOneWidget);
    expect(find.text('approx. 1,240 px²'), findsOneWidget);

    await pumpComponent(
      tester,
      CheckListRow(
        capturedAt: at,
        area: null,
        measurement: MeasurementState.notAvailable,
        approximate: true,
        onTap: () {},
      ),
    );
    expect(find.text(kMissingNumber), findsOneWidget);
  });

  testWidgets('no overflow at 360pt, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      SizedBox(
        width: 360,
        child: CheckListRow(
          capturedAt: at,
          area: 18.4,
          measurement: MeasurementState.calibrated,
          approximate: true,
          delta: -2.1,
          deltaApproximate: true,
          review: ReviewStatus.reviewed,
          onTap: () {},
        ),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}
