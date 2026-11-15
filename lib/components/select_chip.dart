import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// A selectable chip / slot (component_inventory.md C18): time slots,
/// appointment type, the wound-site picker.
///
/// States (never colour alone):
/// - unselected: subtle fill, border;
/// - selected: primary fill, white text and a check icon;
/// - disabled / taken: strikethrough, `block` icon, read as "unavailable".
///
/// At least 48px tall; long labels wrap and are never truncated.
class SelectChip extends StatelessWidget {
  const SelectChip({
    super.key,
    required this.label,
    this.selected = false,
    this.enabled = true,
    this.icon,
    this.onTap,
  });

  final String label;
  final bool selected;

  /// False shows the taken / unavailable look (strikethrough + block icon).
  final bool enabled;

  /// Optional leading icon (e.g. `location_on` for the wound site). Replaced
  /// by the check icon when selected and by `block` when disabled.
  final IconData? icon;
  final VoidCallback? onTap;

  static const double minHeight = 48;

  @override
  Widget build(BuildContext context) {
    final active = enabled && onTap != null;
    final Color fill;
    final Color foreground;
    final Color border;
    if (!enabled) {
      fill = AppColors.surfaceSubtle;
      foreground = AppColors.textDisabled;
      border = AppColors.border;
    } else if (selected) {
      fill = AppColors.primary;
      foreground = AppColors.onPrimary;
      border = AppColors.primary;
    } else {
      fill = AppColors.surface;
      foreground = AppColors.textHeading;
      border = AppColors.borderInput;
    }
    final IconData? shownIcon = !enabled ? Icons.block : (selected ? Icons.check : icon);

    return Semantics(
      button: true,
      selected: selected,
      enabled: active,
      label: enabled ? label : '$label, unavailable',
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.mdAll, side: BorderSide(color: border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: active ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.smd, vertical: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (shownIcon != null) ...[
                    Icon(shownIcon, size: 18, color: foreground),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTypography.labelMd.copyWith(
                        color: foreground,
                        decoration: enabled ? null : TextDecoration.lineThrough,
                        decorationColor: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
