import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Colour of a [StatusChip] (component_inventory.md C14). Same set as
/// IconTileTone. Every chip also has an icon and a label, so the tone is
/// never the only signal.
enum StatusTone { primary, neutral, success, warning, danger }

/// Size of a [StatusChip]. Both use 14px text (labelMd).
enum ChipSize {
  /// Dense rows: icon 16, min height 28.
  sm,

  /// Default: icon 18, min height 32.
  md,
}

/// A small status pill: icon + label (C14). Not interactive.
///
/// Long labels wrap to two lines, then end with an ellipsis; screen readers
/// get the full label.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.icon,
    this.tone = StatusTone.neutral,
    this.size = ChipSize.md,
    this.outlined = false,
  });

  final String label;
  final IconData icon;
  final StatusTone tone;
  final ChipSize size;

  /// Adds a 1px [borderFor] outline in the chip's tone (appointment cards,
  /// decision AQ). The fill, icon and label stay the same.
  final bool outlined;

  /// Fill and text / icon colour for [tone].
  static (Color fill, Color foreground) colorsFor(StatusTone tone) => switch (tone) {
        StatusTone.primary => (AppColors.surfaceSelected, AppColors.primaryPressed),
        StatusTone.neutral => (AppColors.surfaceSubtle, AppColors.textSecondary),
        StatusTone.success => (AppColors.successBg, AppColors.success),
        StatusTone.warning => (AppColors.warningBg, AppColors.warning),
        StatusTone.danger => (AppColors.dangerBg, AppColors.danger),
      };

  /// A 1px outline colour in [tone] (AreaDeltaChip, decision AN; [outlined]).
  static Color borderFor(StatusTone tone) => switch (tone) {
        StatusTone.primary => AppColors.primaryBorder,
        StatusTone.neutral => AppColors.border,
        StatusTone.success => AppColors.successBorder,
        StatusTone.warning => AppColors.warningBorder,
        StatusTone.danger => AppColors.dangerBorder,
      };

  @override
  Widget build(BuildContext context) {
    final (fill, foreground) = colorsFor(tone);
    final (double iconSize, double minHeight, EdgeInsets padding) = switch (size) {
      ChipSize.sm => (
          16,
          28,
          const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
        ),
      ChipSize.md => (
          18,
          32,
          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
    };

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadii.fullAll,
            border: outlined ? Border.all(color: borderFor(tone)) : null,
          ),
          child: Padding(
            padding: padding,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: iconSize, color: foreground),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMd.copyWith(color: foreground),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
