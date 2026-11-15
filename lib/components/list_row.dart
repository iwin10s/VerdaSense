import 'package:flutter/material.dart';

import 'package:verdasense/components/app_card.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// A tappable or static row: leading slot, title, optional subtitle, and a
/// value or chevron on the right (component_inventory.md C20).
///
/// Min height 52. Title and subtitle wrap to two lines; at large text sizes
/// the value moves under the title instead of being cut off.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.leading,
    this.onTap,
    this.showChevron,
    this.destructive = false,
    this.enabled = true,
    this.valueSemanticsLabel,
    this.trailing,
    this.footer,
  });

  final String title;
  final String? subtitle;

  /// Right-aligned value, e.g. a phone number.
  final String? value;

  /// What screen readers hear for [value], when it differs (e.g.
  /// "approximately 18.4 cm²").
  final String? valueSemanticsLabel;

  /// A widget in the value's place (e.g. area + change). Used instead of
  /// [value]; like the value, it moves under the title at large text.
  final Widget? trailing;

  /// A widget under the title and subtitle (e.g. a review chip).
  final Widget? footer;

  /// An Icon, IconTile or WoundThumbnail. Plain icons get 22px in
  /// textSecondary (danger when [destructive]).
  final Widget? leading;
  final VoidCallback? onTap;

  /// Defaults to true when [onTap] is set.
  final bool? showChevron;

  /// Danger text and icon (e.g. "Sign out").
  final bool destructive;
  final bool enabled;

  /// Above this text scale the value goes under the title.
  static const double valueBelowTitleScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final titleColor = !enabled
        ? AppColors.textDisabled
        : destructive
            ? AppColors.danger
            : AppColors.textBody;
    final iconColor = !enabled
        ? AppColors.textDisabled
        : destructive
            ? AppColors.danger
            : AppColors.textSecondary;
    assert(value == null || trailing == null, 'Use value or trailing, not both');
    final valueBelow = (value != null || trailing != null) &&
        MediaQuery.textScalerOf(context).scale(1) > valueBelowTitleScale;
    final chevron = showChevron ?? onTap != null;

    final Widget? valueText = trailing ?? (value == null
        ? null
        : Text(
            value!,
            semanticsLabel: valueSemanticsLabel,
            textAlign: valueBelow ? TextAlign.start : TextAlign.end,
            style: AppTypography.bodyMd.copyWith(
              color: enabled ? AppColors.textSecondary : AppColors.textDisabled,
            ),
          ));

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.smd,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              IconTheme.merge(
                data: IconThemeData(color: iconColor, size: 22),
                child: leading!,
              ),
              const SizedBox(width: AppSpacing.smd),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyLg.copyWith(
                      color: titleColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.copyWith(
                        color: enabled ? AppColors.textSecondary : AppColors.textDisabled,
                      ),
                    ),
                  if (footer != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    footer!,
                  ],
                  if (valueBelow) ...[
                    const SizedBox(height: AppSpacing.xs),
                    valueText!,
                  ],
                ],
              ),
            ),
            if (valueText != null && !valueBelow) ...[
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: valueText),
            ],
            if (chevron) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.chevron_right, size: 20, color: iconColor),
            ],
          ],
        ),
      ),
    );

    if (onTap == null) return MergeSemantics(child: row);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        child: InkWell(onTap: enabled ? onTap : null, child: row),
      ),
    );
  }
}

/// Rows grouped in one card with inset dividers (Profile-style groups,
/// C20). The group heading stays an overline SectionHeader above it.
class ListRowGroup extends StatelessWidget {
  const ListRowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: AppCardPadding.none,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                indent: AppSpacing.md,
                endIndent: AppSpacing.md,
                color: AppColors.divider,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}
