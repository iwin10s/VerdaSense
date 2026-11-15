import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Shape of a [LegendItem] swatch.
enum SwatchShape { dot, square }

/// The three tissue types, with their fixed labels and colours
/// (component_inventory.md C27, decision AO).
enum TissueType {
  granulation('Healthy (granulation)', AppColors.tissueGranulation, AppColors.tissueGranulationEdge),
  slough('Slough (yellow, soft)', AppColors.tissueSlough, AppColors.tissueSloughEdge),
  necrotic('Dead tissue (necrotic)', AppColors.tissueNecrotic, AppColors.tissueNecroticEdge);

  const TissueType(this.label, this.color, this.edge);

  final String label;
  final Color color;

  /// Thin darker outline, so the swatch stays visible on white.
  final Color edge;
}

/// One legend row: swatch, label (wraps, never cut off) and an optional
/// value aligned right (C27). At large text the value moves under the label.
class LegendItem extends StatelessWidget {
  const LegendItem({
    super.key,
    required this.color,
    required this.label,
    this.edgeColor,
    this.description,
    this.value,
    this.shape = SwatchShape.dot,
  });

  final Color color;

  /// Thin outline around the swatch (e.g. the tissue edge colours).
  final Color? edgeColor;
  final String label;
  final String? description;
  final String? value;
  final SwatchShape shape;

  /// Above this text scale the value goes under the label.
  static const double valueBelowScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final below = value != null && MediaQuery.textScalerOf(context).scale(1) > valueBelowScale;
    final labelStyle = AppTypography.bodyMd.copyWith(color: AppColors.textBody);
    final valueStyle = AppTypography.bodyMd.copyWith(
      color: AppColors.textHeading,
      fontWeight: FontWeight.w700,
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: labelStyle),
        if (description != null)
          Text(description!, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
        if (below) Text(value!, style: valueStyle),
      ],
    );

    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: shape == SwatchShape.dot ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: shape == SwatchShape.square ? BorderRadius.circular(2) : null,
                border: edgeColor == null ? null : Border.all(color: edgeColor!),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: text),
          if (value != null && !below) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(value!, style: valueStyle),
          ],
        ],
      ),
    );
  }
}

/// The tissue legend (C27): always under the image or bar, never beside it.
///
/// With [showPercentages], values are whole numbers that sum to 100
/// (largest remainder, [roundPercentsTo100]).
class TissueLegend extends StatelessWidget {
  const TissueLegend({
    super.key,
    this.granulation,
    this.slough,
    this.necrotic,
    this.showPercentages = true,
  });

  final double? granulation;
  final double? slough;
  final double? necrotic;
  final bool showPercentages;

  /// The rounded percentages in [TissueType] order, or null when not shown.
  List<int>? get roundedPercents => showPercentages
      ? roundPercentsTo100([granulation ?? 0, slough ?? 0, necrotic ?? 0])
      : null;

  @override
  Widget build(BuildContext context) {
    final percents = roundedPercents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < TissueType.values.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          LegendItem(
            color: TissueType.values[i].color,
            edgeColor: TissueType.values[i].edge,
            label: TissueType.values[i].label,
            value: percents == null ? null : '${percents[i]}%',
          ),
        ],
      ],
    );
  }
}
