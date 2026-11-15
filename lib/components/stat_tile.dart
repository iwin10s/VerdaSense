import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/icon_tile.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// A label / value pair (component_inventory.md C22): the Booked dialog's
/// summary rows ("Thu, 23 Oct 2026" / "10:30 AM").
///
/// - [label]: optional overline above the value.
/// - [value]: null shows "—" (a missing value, decision on missing numbers).
/// - [detail]: optional second line; hidden when null.
/// - [icon]: optional leading icon tile, in [tone].
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    this.label,
    this.detail,
    this.icon,
    this.tone = IconTileTone.primary,
    this.trailing,
  });

  final String? value;
  final String? label;
  final String? detail;
  final IconData? icon;
  final IconTileTone tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final shown = (value == null || value!.isEmpty) ? kMissingNumber : value!;
    final spoken = [?label, shown == kMissingNumber ? 'not available' : shown, ?detail].join(', ');
    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            IconTile(icon: icon!, size: IconTileSize.sm, tone: tone),
            const SizedBox(width: AppSpacing.smd),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (label != null)
                  Text(label!.toUpperCase(), style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
                Text(
                  shown,
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w600),
                ),
                if (detail != null)
                  Text(detail!, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
