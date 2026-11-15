import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/metric_value.dart';
import 'package:verdasense/components/state_view.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Which wound-size chart (component_inventory.md C25).
enum ChartVariant {
  /// Axes, grid, tooltips, latest-value label (Progress).
  full,

  /// Small line, first and last values only (Home wound card).
  sparkline,
}

/// One check on a [WoundSizeChart].
class ChartPoint {
  const ChartPoint({required this.date, required this.value, required this.approximate});

  final DateTime date;
  final double value;

  /// Box area (decision AM: required, so a box value is never drawn as
  /// exact).
  final bool approximate;
}

/// Wound size over time (C25, decision AM).
///
/// - x-axis by real date, so uneven gaps between checks show as uneven.
/// - Each run of points measured the same way is its own line; runs are never
///   joined. In [ChartVariant.full], box runs are dashed with a one-line key.
/// - [ChartVariant.full]: y-axis from 0, so small changes aren't exaggerated.
/// - [ChartVariant.sparkline]: only the latest run (the latest check's
///   method), with its first and last values.
///
/// All points must share one unit ([state]); the screen passes only the
/// latest check's unit.
class WoundSizeChart extends StatelessWidget {
  const WoundSizeChart({
    super.key,
    required this.points,
    required this.state,
    this.variant = ChartVariant.full,
    this.onPointTap,
    this.loading = false,
  });

  final List<ChartPoint> points;
  final MeasurementState state;
  final ChartVariant variant;
  final ValueChanged<int>? onPointTap;
  final bool loading;

  static const String dashedKey = 'Dashed: approx., from the box you drew';
  static const String oneCheckNote = 'Add another check to see a trend';
  static const double fullHeight = 200;
  static const double sparklineHeight = 48;

  /// The sparkline's first / last value row.
  static const Key sparklineLabelsKey = ValueKey('sparkline-labels');

  bool get _calibrated => state != MeasurementState.uncalibrated;

  List<ChartPoint> get _sorted => [...points]..sort((a, b) => a.date.compareTo(b.date));

  /// The points drawn: everything (full) or the latest run (sparkline).
  List<ChartPoint> get shownPoints {
    final sorted = _sorted;
    if (variant == ChartVariant.full || sorted.isEmpty) return sorted;
    final method = sorted.last.approximate;
    var start = sorted.length - 1;
    while (start > 0 && sorted[start - 1].approximate == method) {
      start--;
    }
    return sorted.sublist(start);
  }

  /// Consecutive runs of [shown] with the same method (indexes into it).
  static List<List<int>> runsOf(List<ChartPoint> shown) {
    final runs = <List<int>>[];
    for (var i = 0; i < shown.length; i++) {
      if (i == 0 || shown[i].approximate != shown[i - 1].approximate) runs.add([]);
      runs.last.add(i);
    }
    return runs;
  }

  String _value(ChartPoint p) =>
      formatArea(p.value, calibrated: _calibrated, approximate: p.approximate);

  /// What screen readers hear instead of the drawing.
  String get semanticsSummary {
    final shown = shownPoints;
    if (shown.isEmpty) return 'Wound size chart, no checks yet';
    String spoken(ChartPoint p) => spokenArea(_value(p));
    final first = shown.first;
    final last = shown.last;
    if (shown.length == 1) {
      return 'Wound size chart, 1 check, ${spoken(last)} on ${formatDayMonth(last.date)}';
    }
    final changes = methodChangesOf(shown);
    final changeText = changes.isEmpty
        ? ''
        : ', measured differently from ${changes.map(formatDayMonth).join(' and from ')}';
    return 'Wound size chart, ${shown.length} checks, from ${spoken(first)} on '
        '${formatDayMonth(first.date)} to ${spoken(last)} on ${formatDayMonth(last.date)}$changeText';
  }

  @override
  Widget build(BuildContext context) {
    final height = variant == ChartVariant.full ? fullHeight : sparklineHeight;
    if (loading) {
      return Semantics(
        label: 'Loading wound size chart',
        child: Container(
          height: height,
          decoration: const BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: AppRadii.mdAll),
        ),
      );
    }
    final shown = shownPoints;
    if (variant == ChartVariant.sparkline) {
      return shown.length < 2 ? const SizedBox.shrink() : _sparkline(shown);
    }
    if (shown.isEmpty) {
      return const StateView(
        kind: StateViewKind.empty,
        title: 'No checks yet',
        message: 'Take a photo to start tracking',
        icon: Icons.show_chart,
      );
    }
    return _full(context, shown);
  }

  double _x(ChartPoint p, DateTime origin) =>
      p.date.difference(origin).inMinutes / Duration.minutesPerDay;

  LineChartBarData _bar(List<FlSpot> spots, {required bool dashed, required bool showDots, double dotRadius = 4, int? emphasise}) =>
      LineChartBarData(
        spots: spots,
        color: AppColors.primary,
        barWidth: 2.5,
        isStrokeCapRound: true,
        dashArray: dashed ? const [6, 4] : null,
        // Flat tint under solid runs; dashed (box) runs stay unfilled
        // (decision AN; no gradient).
        belowBarData: BarAreaData(show: !dashed, color: AppColors.chartFill),
        dotData: FlDotData(
          show: showDots,
          getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
            radius: index == emphasise ? dotRadius + 2.5 : dotRadius,
            color: index == emphasise ? AppColors.primary : AppColors.surface,
            strokeWidth: 2,
            strokeColor: AppColors.primary,
          ),
        ),
      );

  /// Axis-label text scale cap (decision AM): labels are reference marks;
  /// the Latest line, tooltips and summary scale fully.
  static const double axisMaxTextScale = 1.5;

  static const String methodChangeLabel = 'Measured differently\nfrom here';

  /// A "nice" y-axis for values up to [maxValue]: a round step (1, 2, 2.5 or
  /// 5 × 10ⁿ) giving about 4 intervals, a top strictly above [maxValue], and
  /// the decimals every label uses (0, or 1 for steps like 2.5 / 0.5).
  static ({double step, double maxY, int decimals}) niceAxis(double maxValue) {
    if (maxValue <= 0) return (step: 1, maxY: 4, decimals: 0);
    final raw = maxValue / 4;
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    final step = [1.0, 2.0, 2.5, 5.0, 10.0]
            .map((m) => m * magnitude)
            .firstWhere((s) => s >= raw);
    final maxY = ((maxValue / step).floor() + 1) * step;
    final decimals = (step - step.roundToDouble()).abs() < 1e-9 ? 0 : 1;
    return (step: step, maxY: maxY, decimals: decimals);
  }

  /// Dates where a new run starts (the method changes there).
  static List<DateTime> methodChangesOf(List<ChartPoint> shown) => [
        for (var i = 1; i < shown.length; i++)
          if (shown[i].approximate != shown[i - 1].approximate) shown[i].date,
      ];

  /// "12.4 cm²" / "2 Nov 2026" with no-break spaces, so each wraps as one unit.
  static String _nb(String text) => text.replaceAll(' ', ' ');

  /// The "Latest: …" line.
  String latestLine(ChartPoint latest) =>
      'Latest: ${_nb(_value(latest))} · ${_nb(formatDate(latest.date))}';

  Widget _full(BuildContext context, List<ChartPoint> shown) {
    final origin = shown.first.date;
    final runs = runsOf(shown);
    final anyBox = shown.any((p) => p.approximate);
    final maxValue = shown.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    final axis = niceAxis(maxValue);
    final lastX = _x(shown.last, origin);
    final span = lastX == 0 ? 1.0 : lastX;
    // Side padding so the edge dots aren't clipped.
    final padX = span * 0.05;
    final latest = shown.last;

    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: axisMaxTextScale);
    final axisStyle = AppTypography.labelSm.copyWith(color: AppColors.textSecondary);
    String yLabel(double v) => v.toStringAsFixed(axis.decimals);
    Size measure(String text) => (TextPainter(
          text: TextSpan(text: text, style: axisStyle),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout())
            .size;
    final leftReserved = measure(yLabel(axis.maxY)).width + AppSpacing.sm;
    final bottomReserved = measure('16 Sep').height + AppSpacing.sm;

    final bars = [
      for (final run in runs)
        _bar(
          [for (final i in run) FlSpot(_x(shown[i], origin), shown[i].value)],
          dashed: shown[run.first].approximate,
          showDots: true,
          emphasise: run.last == shown.length - 1 ? run.length - 1 : null,
        ),
    ];

    // A thin divider half-way between the checks where the method changes;
    // only the most recent one is labelled, so labels can't overlap.
    final changes = <double>[
      for (var i = 1; i < shown.length; i++)
        if (shown[i].approximate != shown[i - 1].approximate)
          (_x(shown[i - 1], origin) + _x(shown[i], origin)) / 2,
    ];
    final verticalLines = [
      for (var k = 0; k < changes.length; k++)
        VerticalLine(
          x: changes[k],
          color: AppColors.textSecondary,
          strokeWidth: 1,
          dashArray: const [2, 3],
          label: VerticalLineLabel(
            show: k == changes.length - 1,
            // Text on the side with more room.
            alignment: changes[k] > span / 2 ? Alignment.topLeft : Alignment.topRight,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
            labelResolver: (_) => methodChangeLabel,
          ),
        ),
    ];

    Widget axisText(String text) => Text(text, style: axisStyle, textScaler: scaler, maxLines: 1);

    final chart = LineChart(
      LineChartData(
        minX: -padX,
        maxX: span + padX,
        minY: 0,
        maxY: axis.maxY,
        lineBarsData: bars,
        extraLinesData: ExtraLinesData(verticalLines: verticalLines),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: axis.step,
          getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.divider, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: leftReserved,
              interval: axis.step,
              getTitlesWidget: (value, meta) => SideTitleWidget(
                axisSide: meta.axisSide,
                space: AppSpacing.xs,
                child: axisText(yLabel(value)),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: bottomReserved,
              interval: span + 2 * padX,
              getTitlesWidget: (value, meta) {
                // First and last dates only, kept inside the chart: the first
                // left-aligned, the last right-aligned.
                final isFirst = value <= meta.min + 1e-6;
                final isLast = value >= meta.max - 1e-6;
                if (!isFirst && !isLast) return const SizedBox.shrink();
                return SideTitleWidget(
                  axisSide: meta.axisSide,
                  space: AppSpacing.xs,
                  fitInside: SideTitleFitInsideData.fromTitleMeta(meta, distanceFromEdge: 0),
                  child: axisText(formatDayMonth(isFirst ? origin : latest.date)),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchCallback: onPointTap == null
              ? null
              : (event, response) {
                  if (event is! FlTapUpEvent) return;
                  final spot = response?.lineBarSpots?.firstOrNull;
                  if (spot == null) return;
                  onPointTap!(runs[spot.barIndex][spot.spotIndex]);
                },
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => AppColors.textHeading,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  '${formatDate(shown[runs[s.barIndex][s.spotIndex]].date)}\n'
                  '${_value(shown[runs[s.barIndex][s.spotIndex]])}',
                  AppTypography.labelMd.copyWith(color: AppColors.surface),
                ),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The latest value, labelled (not shown by the bigger dot alone).
        ExcludeSemantics(
          child: Text(
            latestLine(latest),
            style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        // The y-axis unit.
        ExcludeSemantics(child: axisText(_calibrated ? 'cm²' : 'px²')),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          label: semanticsSummary,
          excludeSemantics: true,
          child: SizedBox(height: fullHeight, child: chart),
        ),
        if (shown.length == 1) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(oneCheckNote, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
        ],
        if (!_calibrated) ...[
          const SizedBox(height: AppSpacing.xs),
          Text('Area in px² (no scale set)', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
        ],
        if (anyBox) ...[
          const SizedBox(height: AppSpacing.sm),
          ExcludeSemantics(
            child: Row(
              children: [
                const SizedBox(width: 24, child: CustomPaint(painter: _DashPainter(), size: Size(24, 2))),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(dashedKey, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Minimum sparkline y-span as a fraction of the run's mean (decision AM):
  /// changes under the ±10% trend threshold look nearly flat, so the line
  /// can't contradict the trend badge.
  static const double sparklineMinSpanOfMean = 0.20;

  /// The sparkline's y-range: fitted to [values] with 15% padding, but never
  /// narrower than [sparklineMinSpanOfMean] × mean, centred on the data.
  static (double, double) sparklineRange(List<double> values) {
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final mean = values.reduce((a, b) => a + b) / values.length;
    final minSpan = mean > 0 ? mean * sparklineMinSpanOfMean : 1.0;
    final padded = (maxV - minV) * 1.3;
    final span = padded > minSpan ? padded : minSpan;
    final centre = (maxV + minV) / 2;
    return (centre - span / 2, centre + span / 2);
  }

  Widget _sparkline(List<ChartPoint> shown) {
    final origin = shown.first.date;
    final (minY, maxY) = sparklineRange([for (final p in shown) p.value]);
    final maxX = _x(shown.last, origin);
    final labelStyle = AppTypography.labelSm.copyWith(color: AppColors.textSecondary);

    return Semantics(
      label: semanticsSummary,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The last point sits on the right edge, with the last label
          // right-aligned under it (fl_chart doesn't clip dots by default, and
          // the card's padding leaves room for them).
          SizedBox(
            height: sparklineHeight,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: maxX == 0 ? 1 : maxX,
                minY: minY,
                maxY: maxY,
                lineBarsData: [
                  _bar(
                    [for (final p in shown) FlSpot(_x(p, origin), p.value)],
                    dashed: false,
                    showDots: true,
                    dotRadius: 2.5,
                    emphasise: shown.length - 1,
                  ),
                ],
                titlesData: const FlTitlesData(show: false),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            key: sparklineLabelsKey,
            // spaceBetween (not a Spacer): a Spacer leaves the last label's
            // unused flex share empty after it, so it stopped short of the edge.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(_value(shown.first), style: labelStyle)),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  _value(shown.last),
                  textAlign: TextAlign.end,
                  style: labelStyle.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The dashed-line sample in the key.
class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary
      ..strokeWidth = 2.5;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, size.height / 2), Offset((x + 6).clamp(0, size.width), size.height / 2), paint);
      x += 10;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
