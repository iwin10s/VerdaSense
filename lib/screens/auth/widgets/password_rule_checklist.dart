import 'package:flutter/material.dart';

import 'package:verdasense/screens/auth/auth_validation.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// The three password rules under Create account's Password field.
///
/// Met: `check_circle` + success text. Unmet: `radio_button_unchecked` +
/// secondary text. Never colour alone: the icon changes too, and each row
/// reads "8+ characters, met" / "8+ characters, not met" (etc.) to screen readers.
class PasswordRuleChecklist extends StatelessWidget {
  const PasswordRuleChecklist({super.key, required this.rules});

  final PasswordRules rules;

  static const String lengthLabel = '8+ characters';
  static const String upperLowerLabel = 'Upper and lowercase';
  static const String numberSymbolLabel = 'A number and symbol';

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: AppRadii.mdAll,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.smd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RuleRow(label: lengthLabel, met: rules.length),
            const SizedBox(height: AppSpacing.sm),
            _RuleRow(label: upperLowerLabel, met: rules.upperLower),
            const SizedBox(height: AppSpacing.sm),
            _RuleRow(label: numberSymbolLabel, met: rules.numberSymbol),
          ],
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color = met ? AppColors.success : AppColors.textSecondary;
    return Semantics(
      label: '$label, ${met ? 'met' : 'not met'}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 18,
            color: color,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySm.copyWith(
                color: color,
                fontWeight: met ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
