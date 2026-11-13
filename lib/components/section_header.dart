import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Style of a [SectionHeader] (component_inventory.md C3).
enum SectionHeaderStyle {
  /// 17px semibold heading.
  title,

  /// 12px uppercase grey label (one of the allowed 12px uses).
  overline,
}

/// Heading for a section of a screen (C3).
///
/// Right side, in priority order: [trailing] slot, else the action
/// ([actionLabel] + [onAction], both required), else [trailingText] (grey,
/// not a link). Long titles wrap to 2 lines, then ellipsis; the right side
/// always stays visible.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.style = SectionHeaderStyle.title,
    this.icon,
    this.trailingText,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  final String title;
  final SectionHeaderStyle style;

  /// Shown before the title in the overline style only.
  final IconData? icon;
  final String? trailingText;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  bool get _isOverline => style == SectionHeaderStyle.overline;

  @override
  Widget build(BuildContext context) {
    final titleStyle = _isOverline
        ? AppTypography.labelSm.copyWith(color: AppColors.textSecondary)
        : AppTypography.titleMd.copyWith(color: AppColors.textHeading);

    final Widget? right =
        trailing ??
        (actionLabel != null && onAction != null
            ? TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: AppTypography.labelMd,
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: Text(actionLabel!, textAlign: TextAlign.end),
              )
            : trailingText != null
            ? Text(
                trailingText!,
                textAlign: TextAlign.end,
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            : null);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (_isOverline && icon != null) ...[
          Icon(icon, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.xs),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              _isOverline ? title.toUpperCase() : title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: titleStyle,
            ),
          ),
        ),
        if (right != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Align(alignment: Alignment.centerRight, child: right),
          ),
        ],
      ],
    );
  }
}
