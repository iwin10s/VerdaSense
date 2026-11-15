import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Size of a [MetricValue].
enum MetricSize { large, medium }

/// Whether a wound area is in cm², px², or missing.
enum MeasurementState { calibrated, uncalibrated, notAvailable }

/// How the area was measured. Screens map the measurement layer's
/// `AreaSource` to this (decision AM).
enum AreaMethod {
  /// From the boxes the patient drew: shown with "Approx., from the box you
  /// drew".
  boundingBox,

  /// From the AI's wound outline.
  mask,
}

/// A wound-area value block (component_inventory.md C24).
///
/// [method] is required so a missed value can never show a box area as
/// exact (decision AM).
class MetricValue extends StatelessWidget {
  const MetricValue({
    super.key,
    this.label,
    required this.value,
    required this.state,
    required this.method,
    this.size = MetricSize.large,
    this.trailing,
    this.footer,
    this.loading = false,
  });

  /// Overline above the number, e.g. "WOUND AREA". Hidden when null.
  final String? label;
  final double? value;
  final MeasurementState state;
  final AreaMethod method;
  final MetricSize size;

  /// e.g. an AreaDeltaChip; beside the number, or under it at large text.
  final Widget? trailing;
  final Widget? footer;
  final bool loading;

  static const String approxCaption = 'Approx., from the box you drew';
  static const String noScaleCaption = 'No scale set';
  static const String notMeasuredCaption = 'Not measured';

  /// Above this text scale the trailing widget goes under the number.
  static const double trailingBelowScale = 1.3;

  bool get _available => state != MeasurementState.notAvailable && value != null;

  String get _numberText {
    if (!_available) return kMissingNumber;
    // formatArea adds the unit; the unit is styled separately below.
    final text = formatArea(value, calibrated: state == MeasurementState.calibrated);
    return text.substring(0, text.lastIndexOf(' '));
  }

  String get _unit => state == MeasurementState.uncalibrated ? 'px²' : 'cm²';

  /// What screen readers hear for the value.
  String get semanticsLabel {
    final prefix = label == null ? '' : '$label, ';
    if (!_available) return '${prefix}not measured';
    final text = formatArea(value, calibrated: state == MeasurementState.calibrated);
    final approx = method == AreaMethod.boundingBox ? 'approximately ' : '';
    final from = method == AreaMethod.boundingBox ? ', from the box you drew' : '';
    final scale = state == MeasurementState.uncalibrated ? ', no scale set' : '';
    return '$prefix$approx$text$from$scale';
  }

  @override
  Widget build(BuildContext context) {
    final numberStyle = (size == MetricSize.large ? AppTypography.metricDisplay : AppTypography.titleMd)
        .copyWith(color: AppColors.textHeading);
    final unitStyle = AppTypography.titleMd.copyWith(color: AppColors.textSecondary);

    if (loading) {
      return Semantics(
        label: 'Loading wound area',
        child: Container(
          width: 120,
          height: size == MetricSize.large ? 34 : 24,
          decoration: const BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: AppRadii.smAll),
        ),
      );
    }

    final number = Text.rich(
      TextSpan(children: [
        TextSpan(text: _numberText, style: numberStyle),
        if (_available) TextSpan(text: ' $_unit', style: unitStyle),
      ]),
    );

    // The number (and caption) are read as one label; the trailing chip
    // keeps its own.
    final spokenNumber = Semantics(label: semanticsLabel, excludeSemantics: true, child: number);

    // px² values are always box-based, so they get both captions.
    final captions = <String>[
      if (!_available) notMeasuredCaption,
      if (_available && state == MeasurementState.uncalibrated) noScaleCaption,
      if (_available && method == AreaMethod.boundingBox) approxCaption,
    ];

    final trailingBelow = MediaQuery.textScalerOf(context).scale(1) > trailingBelowScale;

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label != null) ...[
            ExcludeSemantics(
              child: Text(
                label!.toUpperCase(),
                style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          if (trailing == null || trailingBelow)
            spokenNumber
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [spokenNumber, trailing!],
            ),
          for (final caption in captions) ...[
            const SizedBox(height: AppSpacing.xs),
            ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(Icons.info_outline, size: 16, color: AppColors.textSecondary),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      caption,
                      style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (trailing != null && trailingBelow) ...[
            const SizedBox(height: AppSpacing.sm),
            trailing!,
          ],
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.sm),
            footer!,
          ],
        ],
      ),
    );
  }
}
