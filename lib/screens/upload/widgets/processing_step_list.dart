import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Where one step stands.
enum ProcessingStepState { done, active, pending }

/// One row of [ProcessingStepList].
class ProcessingStep {
  const ProcessingStep({required this.label, required this.state});

  final String label;
  final ProcessingStepState state;
}

/// Analyse's steps (Stitch "Step 3 of 3: Analysing"; inventory
/// `ProcessingStepList`). **Indeterminate (decided):** no percentage, no
/// progress bar. Done = check icon, active = spinner, pending = hourglass;
/// each also says its state to screen readers (never colour alone).
class ProcessingStepList extends StatelessWidget {
  const ProcessingStepList({super.key, required this.steps});

  final List<ProcessingStep> steps;

  static const Map<ProcessingStepState, String> stateNames = {
    ProcessingStepState.done: 'done',
    ProcessingStepState.active: 'in progress',
    ProcessingStepState.pending: 'waiting',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final step in steps) ...[
          if (step != steps.first) const SizedBox(height: AppSpacing.smd),
          Semantics(
            label: '${step.label}, ${stateNames[step.state]}',
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: 24,
                  child: switch (step.state) {
                    ProcessingStepState.done => const Icon(Icons.check_circle, color: AppColors.success),
                    ProcessingStepState.active => const Padding(
                        padding: EdgeInsets.all(3),
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ProcessingStepState.pending => const Icon(Icons.hourglass_empty, color: AppColors.textDisabled),
                  },
                ),
                const SizedBox(width: AppSpacing.smd),
                Expanded(
                  child: Text(
                    step.label,
                    style: AppTypography.bodyMd.copyWith(
                      color: step.state == ProcessingStepState.pending ? AppColors.textSecondary : AppColors.textBody,
                      fontWeight: step.state == ProcessingStepState.active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
