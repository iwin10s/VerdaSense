import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// Surface style of an [AppCard] (component_inventory.md C2).
enum AppCardVariant {
  /// White with a 1px border. Default.
  outlined,

  /// Subtle tonal fill, no border (tips, summaries).
  subtle,

  /// Selected: light blue fill, primary border and a visible check icon.
  selected,
}

/// Inner padding of an [AppCard]: 0, 16 or 20.
enum AppCardPadding { none, md, lg }

/// Flat card container (C2). No shadow; depth comes from the border.
///
/// [onTap] adds an ink ripple and button semantics. The selected variant
/// shows a check icon top-right unless [showSelectedIndicator] is false (for
/// children that already show their own tick).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.variant = AppCardVariant.outlined,
    this.padding = AppCardPadding.md,
    this.onTap,
    this.semanticLabel,
    this.showSelectedIndicator = true,
  });

  final Widget child;
  final AppCardVariant variant;
  final AppCardPadding padding;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool showSelectedIndicator;

  static const double _indicatorSize = 20;

  @override
  Widget build(BuildContext context) {
    final (Color fill, BorderSide side) = switch (variant) {
      AppCardVariant.outlined => (
        AppColors.surface,
        const BorderSide(color: AppColors.border),
      ),
      AppCardVariant.subtle => (AppColors.surfaceSubtle, BorderSide.none),
      AppCardVariant.selected => (
        AppColors.surfaceSelected,
        const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    };

    final insets = switch (padding) {
      AppCardPadding.none => EdgeInsets.zero,
      AppCardPadding.md => const EdgeInsets.all(AppSpacing.md),
      AppCardPadding.lg => const EdgeInsets.all(AppSpacing.cardPaddingLg),
    };

    final bool selected = variant == AppCardVariant.selected;

    Widget content = Padding(padding: insets, child: child);
    if (selected && showSelectedIndicator) {
      content = Stack(
        children: [
          content,
          const Positioned(
            top: AppSpacing.sm,
            right: AppSpacing.sm,
            child: ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  size: _indicatorSize,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      );
    }

    final shape = RoundedRectangleBorder(
      borderRadius: AppRadii.lgAll,
      side: side,
    );

    return Semantics(
      container: true,
      button: onTap != null ? true : null,
      selected: selected ? true : null,
      label: semanticLabel,
      child: Material(
        color: fill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? content
            : InkWell(onTap: onTap, customBorder: shape, child: content),
      ),
    );
  }
}
