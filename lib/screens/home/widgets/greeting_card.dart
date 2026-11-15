import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Home's greeting (component_inventory.md R2): a flat card with a heading
/// and an optional line under it ("Last check: …" or the new-patient text).
class GreetingCard extends StatelessWidget {
  const GreetingCard({super.key, required this.title, this.message});

  /// e.g. "Good morning, Wing Teng".
  final String title;

  /// Hidden when null.
  final String? message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: AppCardPadding.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: AppTypography.headlineMd.copyWith(color: AppColors.textHeading),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              message!,
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
