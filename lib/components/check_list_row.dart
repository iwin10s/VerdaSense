import 'package:flutter/material.dart';

import 'package:verdasense/components/area_delta_chip.dart';
import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/list_row.dart';
import 'package:verdasense/components/metric_value.dart';
import 'package:verdasense/components/review_chip.dart';
import 'package:verdasense/components/status_chip.dart';
import 'package:verdasense/components/wound_thumbnail.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// One wound check in a history list (component_inventory.md C30), built on
/// [ListRow]: thumbnail, date and time, area and its change.
///
/// [approximate] is required so a box area is never shown as exact
/// (decision AM). The screen decides [delta] and [isBaseline]: the first
/// check after a method change has neither.
class CheckListRow extends StatelessWidget {
  const CheckListRow({
    super.key,
    this.thumbnailUrl,
    this.cacheKey,
    required this.capturedAt,
    required this.area,
    required this.measurement,
    required this.approximate,
    this.delta,
    this.deltaApproximate = false,
    this.isBaseline = false,
    this.review,
    required this.onTap,
    this.trailing,
  });

  final String? thumbnailUrl;
  final String? cacheKey;
  /// Null shows "Date not recorded" (the row is kept, not dropped).
  final DateTime? capturedAt;
  final double? area;
  final MeasurementState measurement;
  final bool approximate;
  final double? delta;
  final bool deltaApproximate;

  /// The wound's first check: shows "Baseline" and no change.
  final bool isBaseline;
  final ReviewStatus? review;
  final VoidCallback onTap;

  /// Replaces the area + change (e.g. a tissue bar in Tissue mode).
  final Widget? trailing;

  static const String baselineLabel = 'Baseline';
  static const String noDateLabel = 'Date not recorded';

  @override
  Widget build(BuildContext context) {
    final calibrated = measurement == MeasurementState.calibrated;
    final areaText = measurement == MeasurementState.notAvailable
        ? kMissingNumber
        : formatArea(area, calibrated: calibrated, approximate: approximate);

    final Widget value = trailing ??
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              areaText,
              semanticsLabel: spokenArea(areaText),
              textAlign: TextAlign.end,
              style: AppTypography.bodyLg.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w700),
            ),
            if (isBaseline)
              Text(
                baselineLabel,
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
              )
            else if (delta != null)
              AreaDeltaChip(
                delta: delta,
                unit: calibrated ? DeltaUnit.cm2 : DeltaUnit.px2,
                style: DeltaStyle.inline,
                approximate: deltaApproximate,
              ),
          ],
        );

    return ListRow(
      // The row reads date, time and area; the photo's label would repeat
      // the date.
      leading: ExcludeSemantics(
        child: WoundThumbnail(
          imageUrl: thumbnailUrl,
          cacheKey: cacheKey,
          semanticLabel: 'Wound photo',
        ),
      ),
      title: capturedAt == null ? noDateLabel : formatDate(capturedAt!),
      subtitle: capturedAt == null ? null : formatTime(capturedAt!),
      trailing: value,
      footer: review == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: ReviewChip(status: review!, size: ChipSize.sm),
            ),
      onTap: onTap,
    );
  }
}
