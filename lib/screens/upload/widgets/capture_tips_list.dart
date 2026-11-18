import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// One capture tip.
class CaptureTip {
  const CaptureTip({required this.icon, required this.title, required this.description});

  final IconData icon;
  final String title;
  final String description;
}

/// Tips for a good photo (Stitch "New Wound Check — Step 1"; inventory
/// `CaptureTipsList`): an `IconTile.sm` + title + description per row.
class CaptureTipsList extends StatelessWidget {
  const CaptureTipsList({super.key, required this.title, required this.tips});

  final String title;
  final List<CaptureTip> tips;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      variant: AppCardVariant.subtle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: AppTypography.titleMd.copyWith(color: AppColors.textHeading)),
          ),
          for (final tip in tips) ...[
            const SizedBox(height: AppSpacing.smd),
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconTile(icon: tip.icon, size: IconTileSize.sm),
                  const SizedBox(width: AppSpacing.smd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tip.title, style: AppTypography.bodyMd.copyWith(
                          color: AppColors.textBody,
                          fontWeight: FontWeight.w600,
                        )),
                        Text(tip.description, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
