import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

ChartPoint _p(int month, int day, double value, {required bool approx}) =>
    ChartPoint(date: DateTime(2026, month, day), value: value, approximate: approx);

final _mixed = [
  _p(9, 16, 26, approx: true),
  _p(9, 23, 23.5, approx: true),
  _p(10, 14, 14.2, approx: false),
  _p(11, 2, 12.4, approx: false),
];

/// The Latest line: value and date use no-break spaces.
String _nb(String lead, String value, String date) =>
    '$lead${value.replaceAll(' ', '\u00A0')} · ${date.replaceAll(' ', '\u00A0')}';

LineChartData _data(WidgetTester tester) =>
    tester.widget<LineChart>(find.byType(LineChart)).data;

void main() {
  testWidgets('full: one line per run, box run dashed, mask run solid; key shown', (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
    final bars = _data(tester).lineBarsData;
    expect(bars, hasLength(2), reason: 'runs are never joined');
    expect(bars[0].spots, hasLength(2));
    expect(bars[0].dashArray, isNotNull, reason: 'box run dashed');
    expect(bars[1].dashArray, isNull);
    expect(find.text(WoundSizeChart.dashedKey), findsOneWidget);
  });

  testWidgets('full: x by real date (days), y from 0', (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
    final data = _data(tester);
    expect(data.minY, 0);
    final xs = data.lineBarsData.expand((b) => b.spots).map((s) => s.x).toList();
    expect(xs, [0, 7, 28, 47], reason: 'days since the first check, not indexes');
  });

  testWidgets('full: single-point run still shows its dot; all mask → no key', (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: [
      _p(10, 1, 14, approx: false),
      _p(10, 8, 17, approx: true),
      _p(10, 20, 12, approx: false),
    ], state: MeasurementState.calibrated));
    final bars = _data(tester).lineBarsData;
    expect(bars.map((b) => b.spots.length), [1, 1, 1]);
    expect(bars.every((b) => b.dotData.show), isTrue);

    await pumpComponent(tester, WoundSizeChart(points: [
      _p(10, 1, 14, approx: false),
      _p(10, 20, 12, approx: false),
    ], state: MeasurementState.calibrated));
    expect(find.text(WoundSizeChart.dashedKey), findsNothing);
  });

  testWidgets('full: the latest value is labelled in text; semantics summary', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
    expect(find.text(_nb('Latest: ', '12.4 cm²', '2\u00A0Nov\u00A02026')), findsOneWidget);
    expect(
      find.bySemanticsLabel(
          'Wound size chart, 4 checks, from approximately 26.0 cm² on 16\u00A0Sep to 12.4 cm² on 2\u00A0Nov, '
          'measured differently from 14\u00A0Oct'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('full: 0 checks and 1 check', (tester) async {
    await pumpComponent(tester, const WoundSizeChart(points: [], state: MeasurementState.calibrated));
    expect(find.text('No checks yet'), findsOneWidget);
    await pumpComponent(tester,
        WoundSizeChart(points: [_p(10, 14, 18.4, approx: true)], state: MeasurementState.calibrated));
    expect(find.text(WoundSizeChart.oneCheckNote), findsOneWidget);
  });

  testWidgets('sparkline: only the latest run; first/last labels and summary of that run',
      (tester) async {
    final handle = tester.ensureSemantics();
    final chart = WoundSizeChart(
        points: _mixed, state: MeasurementState.calibrated, variant: ChartVariant.sparkline);
    expect(chart.shownPoints.map((p) => p.value), [14.2, 12.4]);
    await pumpComponent(tester, chart);
    expect(_data(tester).lineBarsData.single.spots, hasLength(2));
    expect(find.text('14.2 cm²'), findsOneWidget);
    expect(find.text('12.4 cm²'), findsOneWidget);
    expect(find.textContaining('26.0'), findsNothing);
    expect(find.bySemanticsLabel(
        'Wound size chart, 2 checks, from 14.2 cm² on 14\u00A0Oct to 12.4 cm² on 2\u00A0Nov'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('sparkline: hidden with fewer than 2 points in the latest run', (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: [
      _p(10, 1, 20, approx: true),
      _p(10, 20, 12, approx: false),
    ], state: MeasurementState.calibrated, variant: ChartVariant.sparkline));
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('px² caption; no overflow at 360pt, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      WoundSizeChart(points: [
        _p(10, 1, 1240, approx: true),
        _p(10, 20, 980, approx: true),
      ], state: MeasurementState.uncalibrated),
      width: 360,
      textScale: 2.0,
    );
    expect(find.text('Area in px² (no scale set)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sparkline: two points 2% apart draw a near-flat line (min span 20% of mean)',
      (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: [
      _p(10, 1, 10.0, approx: false),
      _p(10, 20, 10.2, approx: false),
    ], state: MeasurementState.calibrated, variant: ChartVariant.sparkline));
    final data = _data(tester);
    final range = data.maxY - data.minY;
    expect(range, greaterThanOrEqualTo(0.2 * 10.1 - 1e-9));
    // The 0.2 difference fills about a tenth of the height: nearly flat.
    expect(0.2 / range, lessThan(0.11));
    expect((data.minY + data.maxY) / 2, closeTo(10.1, 1e-9), reason: 'centred on the data');
  });

  test('sparklineRange: large changes keep their fitted range', () {
    final (lo, hi) = WoundSizeChart.sparklineRange([26, 12]);
    expect(hi - lo, closeTo(14 * 1.3, 1e-9));
  });

  testWidgets('full: "Latest" label says approx. when the latest check is box-based',
      (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: [
      _p(9, 16, 26, approx: true),
      _p(10, 14, 18.4, approx: true),
    ], state: MeasurementState.calibrated));
    expect(find.text(_nb('Latest: ', 'approx. 18.4 cm²', '14\u00A0Oct\u00A02026')), findsOneWidget);
  });

  group('full chart axes (gallery review)', () {
    test('niceAxis: round steps, top strictly above the data, one decimal rule', () {
      final a = WoundSizeChart.niceAxis(26);
      expect((a.step, a.maxY, a.decimals), (10.0, 30.0, 0));
      final b = WoundSizeChart.niceAxis(20);
      expect((b.step, b.maxY), (5.0, 25.0), reason: 'max strictly above the highest value');
      final c = WoundSizeChart.niceAxis(9);
      expect((c.step, c.maxY, c.decimals), (2.5, 10.0, 1));
      final d = WoundSizeChart.niceAxis(1240);
      expect((d.step, d.maxY, d.decimals), (500.0, 1500.0, 0));
      expect(WoundSizeChart.niceAxis(0).maxY, greaterThan(0));
    });

    testWidgets('chart uses the nice axis: interval = step, maxY ≥ every value', (tester) async {
      await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
      final data = _data(tester);
      expect(data.maxY, 30);
      expect(data.titlesData.leftTitles.sideTitles.interval, 10);
      final top = data.lineBarsData.expand((b) => b.spots).map((s) => s.y).reduce((a, b) => a > b ? a : b);
      expect(data.maxY, greaterThan(top));
      expect(data.minX, lessThan(0), reason: 'side padding so edge dots are not clipped');
    });

    testWidgets('y-axis shows the unit', (tester) async {
      await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
      expect(find.text('cm²'), findsOneWidget);
    });

    testWidgets('a divider only where the method changes; most recent one labelled', (tester) async {
      await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
      final lines = _data(tester).extraLinesData.verticalLines;
      expect(lines, hasLength(1));
      expect(lines.single.x, closeTo((7 + 28) / 2, 1e-9), reason: 'between the box and mask checks');
      expect(lines.single.label.show, isTrue);
      expect(WoundSizeChart.methodChangeLabel, contains('Measured differently'));

      await pumpComponent(tester, WoundSizeChart(points: [
        _p(10, 1, 14, approx: false),
        _p(10, 20, 12, approx: false),
      ], state: MeasurementState.calibrated));
      expect(_data(tester).extraLinesData.verticalLines, isEmpty, reason: 'no method change');

      await pumpComponent(tester, WoundSizeChart(points: [
        _p(10, 1, 14, approx: false),
        _p(10, 8, 17, approx: true),
        _p(10, 20, 12, approx: false),
      ], state: MeasurementState.calibrated));
      final two = _data(tester).extraLinesData.verticalLines;
      expect(two.map((l) => l.label.show), [false, true]);
    });

    testWidgets('no overflow at 360pt, text scale 2.0 (mixed runs, divider, key)', (tester) async {
      await pumpComponent(
        tester,
        SizedBox(width: 328, child: WoundSizeChart(points: _mixed, state: MeasurementState.calibrated)),
        width: 360,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('sparkline: last label right-aligned at the edge, under the last point', (tester) async {
    await pumpComponent(
      tester,
      SizedBox(
        width: 300,
        child: WoundSizeChart(points: [
          _p(10, 1, 20, approx: false),
          _p(10, 20, 12, approx: false),
        ], state: MeasurementState.calibrated, variant: ChartVariant.sparkline),
      ),
    );
    final chart = tester.getRect(find.byType(LineChart));
    final last = tester.getRect(find.text('12.0 cm²'));
    expect(last.right, closeTo(chart.right, 0.5));
    expect(tester.widget<LineChart>(find.byType(LineChart)).data.clipData.top, isFalse,
        reason: 'dots at the edge are not clipped');
  });

  testWidgets('flat tint under solid runs; dashed runs unfilled; no gradient', (tester) async {
    await pumpComponent(tester, WoundSizeChart(points: _mixed, state: MeasurementState.calibrated));
    final bars = _data(tester).lineBarsData;
    expect(bars[0].dashArray, isNotNull);
    expect(bars[0].belowBarData.show, isFalse, reason: 'dashed box run unfilled');
    expect(bars[1].belowBarData.show, isTrue);
    expect(bars[1].belowBarData.color, AppColors.chartFill);
    expect(bars[1].belowBarData.gradient, isNull);
  });
}
