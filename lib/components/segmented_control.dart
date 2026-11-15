import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Look of a [SegmentedControl] (component_inventory.md C11).
enum SegmentedStyle {
  /// Full width, tinted track, white selected segment (Latest|Progress|
  /// Compare, Upcoming|Past). 48px track.
  tabs,

  /// Compact rounded pill, filled primary selected segment (Wound size|
  /// Tissue, Outline|Tissue map). 48px track.
  pill,

  /// Over a photo: dark translucent track (Reference's Zoom/Draw). Exactly
  /// the size of Reference's current toggle (46px: its label inherits the
  /// theme's 15px body style), an approved exception to the 48px tap rule
  /// because that size can't change (§7, decision AG).
  overlay,
}

/// One option of a [SegmentedControl].
class SegmentOption {
  const SegmentOption({required this.label, this.icon, this.enabled = true});

  final String label;
  final IconData? icon;
  final bool enabled;
}

/// A row of 2–3 mutually exclusive options (C11).
///
/// Labels are 14px (labelMd; overlay 15px bold to keep Reference's size),
/// one line, ellipsis; screen readers hear
/// "<label>, tab i of n", the selected state, and "unavailable" for a
/// disabled option (never colour alone).
class SegmentedControl extends StatelessWidget {
  // Not const: the asserts read `options.length`, which isn't a constant
  // expression for a List.
  // ignore: prefer_const_constructors_in_immutables
  SegmentedControl({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
    this.style = SegmentedStyle.tabs,
  })  : assert(options.length >= 2 && options.length <= 3, '2–3 options'),
        assert(selectedIndex >= 0 && selectedIndex < options.length, 'index out of range');

  final List<SegmentOption> options;
  final int selectedIndex;

  /// Called with the tapped option's index when it differs from the
  /// selected one.
  final ValueChanged<int> onChanged;
  final SegmentedStyle style;

  @override
  Widget build(BuildContext context) {
    final spec = _SegmentSpec.of(style);
    final fullWidth = style == SegmentedStyle.tabs;

    final segments = [
      for (var i = 0; i < options.length; i++)
        _Segment(
          option: options[i],
          selected: i == selectedIndex,
          semanticLabel: '${options[i].label}, tab ${i + 1} of ${options.length}'
              '${options[i].enabled ? '' : ', unavailable'}',
          spec: spec,
          onTap: options[i].enabled && i != selectedIndex ? () => onChanged(i) : null,
        ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(color: spec.track, borderRadius: spec.trackRadius),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            // Flexible lets pill/overlay segments shrink (ellipsis) on a
            // narrow screen instead of overflowing.
            for (final s in segments) fullWidth ? Expanded(child: s) : Flexible(child: s),
          ],
        ),
      ),
    );
  }
}

class _SegmentSpec {
  const _SegmentSpec({
    required this.track,
    required this.trackRadius,
    required this.segmentRadius,
    required this.selectedFill,
    required this.selectedForeground,
    required this.foreground,
    required this.minHeight,
    required this.padding,
    required this.label,
  });

  final Color track;
  final BorderRadius trackRadius;
  final BorderRadius segmentRadius;
  final Color selectedFill;
  final Color selectedForeground;
  final Color foreground;
  final double minHeight;
  final EdgeInsets padding;
  final TextStyle label;

  static const double iconSize = 18;

  static final TextStyle _overlayLabel =
      AppTypography.bodyMd.copyWith(fontWeight: FontWeight.w700);

  static _SegmentSpec of(SegmentedStyle style) => switch (style) {
        SegmentedStyle.tabs => const _SegmentSpec(
            track: AppColors.surfaceSubtle,
            trackRadius: AppRadii.lgAll,
            segmentRadius: AppRadii.mdAll,
            selectedFill: AppColors.surface,
            selectedForeground: AppColors.primary,
            foreground: AppColors.textSecondary,
            minHeight: 40,
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.smd, vertical: AppSpacing.sm),
            label: AppTypography.labelMd,
          ),
        SegmentedStyle.pill => const _SegmentSpec(
            track: AppColors.surfaceSubtle,
            trackRadius: AppRadii.fullAll,
            segmentRadius: AppRadii.fullAll,
            selectedFill: AppColors.primary,
            selectedForeground: AppColors.onPrimary,
            foreground: AppColors.textSecondary,
            minHeight: 40,
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            label: AppTypography.labelMd,
          ),
        // Reference's current toggle: track padding 4, segment padding
        // 16×8, icon 18, gap 8, label = the inherited bodyMd (15px) in bold.
        SegmentedStyle.overlay => _SegmentSpec(
            track: AppColors.scrim,
            trackRadius: AppRadii.fullAll,
            segmentRadius: AppRadii.fullAll,
            selectedFill: AppColors.primary,
            selectedForeground: AppColors.onPrimary,
            foreground: AppColors.onPrimary,
            minHeight: 0,
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            label: _overlayLabel,
          ),
      };
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.option,
    required this.selected,
    required this.semanticLabel,
    required this.spec,
    required this.onTap,
  });

  final SegmentOption option;
  final bool selected;
  final String semanticLabel;
  final _SegmentSpec spec;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = !option.enabled
        ? AppColors.textDisabled
        : selected
            ? spec.selectedForeground
            : spec.foreground;

    return Semantics(
      button: true,
      selected: selected,
      enabled: option.enabled,
      inMutuallyExclusiveGroup: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: BoxConstraints(minHeight: spec.minHeight),
          padding: spec.padding,
          decoration: BoxDecoration(
            color: selected ? spec.selectedFill : AppColors.transparent,
            borderRadius: spec.segmentRadius,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (option.icon != null) ...[
                Icon(option.icon, size: _SegmentSpec.iconSize, color: color),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: spec.label.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
