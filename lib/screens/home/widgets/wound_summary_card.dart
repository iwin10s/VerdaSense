import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/shared/area_mapping.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// One wound site on Home (component_inventory.md R2, finished in 6b,
/// decision AM): icon, name, trend badge, thumbnail, wound area with the
/// change since the last check, and the wound-size sparkline. The whole card
/// is one button, read once.
///
/// The measurement → component mapping is in lib/screens/shared/area_mapping.dart
/// (decision AM).
class WoundSummaryCard extends StatelessWidget {
  const WoundSummaryCard({super.key, required this.site, required this.onTap, this.now});

  final WoundSiteSummary site;
  final VoidCallback onTap;

  /// "Today" for dates in the current year (no year shown); device clock
  /// when null.
  final DateTime? now;

  static const String detailsLabel = 'View wound details';

  // Measurement layer → component enums: lib/screens/shared/area_mapping.dart
  // (decision AM).

  /// The bottom block (sparkline + link), pinned to the card's bottom.
  static const Key detailsKey = ValueKey('wound-card-details');

  /// The "Wound size (n checks)" header above the sparkline.
  static const Key sparklineHeaderKey = ValueKey('wound-card-sparkline-header');


  @override
  Widget build(BuildContext context) {
    final name = woundSiteLabel(site.site);
    final latest = site.latestCheck;
    final area = site.latestArea;
    final since = site.previousComparableCheck?.createdAt;

    // Change since the last check, only when it used the same method.
    final delta = site.areaDelta == null
        ? null
        : AreaDeltaChip(
            delta: site.areaDelta,
            unit: area.calibrated ? DeltaUnit.cm2 : DeltaUnit.px2,
            suffix: since == null ? null : 'since ${formatDateCompact(since, now: now)}',
            approximate: site.deltaApproximate,
          );

    final metric = MetricValue(
      value: area.value,
      state: measurementStateOf(area),
      method: areaMethodOf(area),
      trailing: delta,
    );

    final trend = areaTrendFor(site.trend);

    // The sparkline draws only the latest run; n is that run's size.
    final sparkline = WoundSizeChart(
      points: chartPointsFor(site),
      state: measurementStateOf(area),
      variant: ChartVariant.sparkline,
    );
    final runSize = sparkline.shownPoints.length;
    final showSparkline = runSize >= 2;

    final checkedOn = latest.createdAt == null ? null : formatDate(latest.createdAt!);

    // One label for the whole card; the sparkline's own summary isn't read.
    final semantics = [
      name,
      AreaTrendBadge.labelFor(trend),
      metric.semanticsLabel,
      if (delta != null) delta.semanticsLabel,
      detailsLabel,
    ].join(', ');

    return AppCard(
      padding: AppCardPadding.lg,
      onTap: onTap,
      semanticLabel: semantics,
      // The card's label summarises its content; without this, AppCard would
      // merge the name, area, chart summary and photo label in again.
      child: ExcludeSemantics(
        // Content on top; the sparkline and "View wound details" pinned to
        // the bottom together. When the carousel gives every card the
        // tallest card's height, the extra space goes between the area and
        // the graph (decision AN, option B).
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
           Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const IconTile(icon: Icons.healing),
                const SizedBox(width: AppSpacing.smd),
                Expanded(
                  // The badge sits beside the name, or wraps under a long one.
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
                      ),
                      AreaTrendBadge(trend: trend, size: ChipSize.sm),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                WoundThumbnail(
                  imageUrl: latest.imageUrl,
                  cacheKey: woundImageCacheKey(latest),
                  size: ThumbSize.lg,
                  semanticLabel: checkedOn == null
                      ? 'Latest photo of $name'
                      : 'Latest photo of $name, $checkedOn',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            metric,
            ],
           ),
           // The graph and the link stay together at the bottom; the
           // carousel's leftover height goes above them (option B).
           Column(
            key: detailsKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            if (showSparkline) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Wound size ($runSize checks)',
                key: sparklineHeaderKey,
                style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xs),
              sparkline,
            ],
            const SizedBox(height: AppSpacing.md),
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
            const SizedBox(height: AppSpacing.smd),
            Row(
              children: [
                Expanded(
                  child: Text(
                    detailsLabel,
                    style: AppTypography.labelMd.copyWith(color: AppColors.primary),
                  ),
                ),
                const Icon(Icons.arrow_forward, size: 18, color: AppColors.primary),
              ],
            ),
            ],
           ),
          ],
        ),
      ),
    );
  }
}

/// Side-scrolling [WoundSummaryCard]s. One site fills the width; with more,
/// cards are 86% wide so the next one peeks in, and scrolling snaps card by
/// card. Cards in a row share the tallest card's height.
class WoundSummaryCarousel extends StatelessWidget {
  const WoundSummaryCarousel({
    super.key,
    required this.sites,
    required this.onOpen,
    this.now,
  });

  final List<WoundSiteSummary> sites;
  final ValueChanged<WoundSiteSummary> onOpen;
  final DateTime? now;

  static const double peekFraction = 0.86;
  static const double gap = AppSpacing.smd;

  @override
  Widget build(BuildContext context) {
    if (sites.length == 1) {
      return WoundSummaryCard(
        site: sites.first,
        onTap: () => onOpen(sites.first),
        now: now,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth * peekFraction;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          physics: _SnapPhysics(extent: cardWidth + gap),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < sites.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  SizedBox(
                    width: cardWidth,
                    child: WoundSummaryCard(
                      site: sites[i],
                      onTap: () => onOpen(sites[i]),
                      now: now,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Snaps to multiples of [extent] (one card plus the gap).
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.extent, super.parent});

  final double extent;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(extent: extent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    var page = position.pixels / extent;
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    final target = (page.roundToDouble() * extent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
