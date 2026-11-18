import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// "STEP 2 OF 4 · Set scale" with a progress bar (component_inventory.md
/// C23; the upload flow: 1 Choose → 2 Set scale → 3 Mark → 4 Analyse).
///
/// The step is shown as text and a bar (never the bar alone) and is one
/// screen-reader node: "Step 2 of 4, Set scale". The label wraps; it is
/// never truncated.
class StepProgressHeader extends StatelessWidget {
  const StepProgressHeader({
    super.key,
    required this.step,
    required this.totalSteps,
    required this.stepLabel,
  }) : assert(totalSteps > 0 && step >= 1 && step <= totalSteps);

  /// 1-based.
  final int step;
  final int totalSteps;

  /// E.g. "Set scale".
  final String stepLabel;

  /// "Step 2 of 4" (the visible text is the uppercase form).
  static String stepText(int step, int totalSteps) => 'Step $step of $totalSteps';

  @override
  Widget build(BuildContext context) {
    final count = stepText(step, totalSteps);
    return Semantics(
      container: true,
      label: '$count, $stepLabel',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              Text(count.toUpperCase(), style: AppTypography.labelMd.copyWith(color: AppColors.primary)),
              Text(stepLabel, style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadii.fullAll,
            child: SizedBox(
              height: 6,
              child: LinearProgressIndicator(
                value: step / totalSteps,
                backgroundColor: AppColors.surfaceSubtle,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
