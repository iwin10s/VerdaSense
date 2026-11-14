import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// One destination in an [AppBottomNav].
class AppNavItem {
  const AppNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;

  /// Filled version, shown when the item is active.
  final IconData activeIcon;
  final String label;
}

/// Bottom navigation (component_inventory.md C10).
///
/// Generic: it knows only [items] and [currentIndex]. Which tab is which
/// (the `AppTab` enum) belongs to the app shell, never to this component.
///
/// Active item: filled icon + primary colour + bolder label (never colour
/// alone), no indicator pill. Labels are capped at [maxTextScale] and scale
/// down to fit one line; the full label stays in semantics.
class AppBottomNav extends StatelessWidget {
  // Not const: the asserts read `items.length`, which isn't a constant
  // expression for a List.
  // ignore: prefer_const_constructors_in_immutables
  AppBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
  }) : assert(items.length >= 2 && items.length <= 5, '2–5 items'),
       assert(currentIndex >= 0 && currentIndex < items.length, 'index out of range');

  final List<AppNavItem> items;
  final int currentIndex;

  /// Fires for every tap, including on the active item.
  final ValueChanged<int> onSelected;

  static const double height = 64;
  static const double maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: height,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: maxTextScale,
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavButton(
                        item: items[i],
                        active: i == currentIndex,
                        semanticLabel: '${items[i].label}, tab ${i + 1} of ${items.length}',
                        onTap: () => onSelected(i),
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

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.active,
    required this.semanticLabel,
    required this.onTap,
  });

  final AppNavItem item;
  final bool active;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.textSecondary;
    return Semantics(
      container: true,
      button: true,
      selected: active,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(active ? item.activeIcon : item.icon, size: 24, color: color),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: AppTypography.labelSm.copyWith(
                      color: color,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
