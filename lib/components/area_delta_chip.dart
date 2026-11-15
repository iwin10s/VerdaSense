import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/status_chip.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Unit of an [AreaDeltaChip] value.
enum DeltaUnit {
  /// cm² (a scale was set), one decimal.
  cm2,

  /// px² (no scale), whole pixels.
  px2,

  /// Percent, one decimal.
  percent,
}

/// Look of an [AreaDeltaChip].
enum DeltaStyle {
  /// Tinted pill, for cards.
  chip,

  /// No fill, for list rows; colour on the icon and value only.
  inline,
}

/// A change in wound area (component_inventory.md C17): arrow + signed value
/// (U+2212 minus) + optional suffix such as "since 7 Oct 2026".
///
/// Smaller → success + arrow down; larger → danger + arrow up; a change that
/// rounds to zero → "No change"; null → "—". Screen readers hear words
/// ("Area 2.1 cm² smaller since 7 Oct 2026"), not a minus sign, so the
/// meaning never relies on colour.
class AreaDeltaChip extends StatelessWidget {
  const AreaDeltaChip({
    super.key,
    required this.delta,
    this.unit = DeltaUnit.cm2,
    this.style = DeltaStyle.chip,
    this.suffix,
    this.approximate = false,
  });

  /// Latest minus earlier; negative = smaller. Null = not available.
  final double? delta;
  final DeltaUnit unit;
  final DeltaStyle style;
  final String? suffix;

  /// Box-based change (decision AL): the value reads "approx. −2.1 cm²" and
  /// screen readers hear "approximately".
  final bool approximate;

  static const String noChangeLabel = 'No change';

  int get _decimals => unit == DeltaUnit.px2 ? 0 : 1;

  /// The delta as the formatters round it; null when not available.
  double? get _rounded {
    final d = delta;
    if (d == null || d.isNaN) return null;
    final factor = _decimals == 0 ? 1 : 10;
    return (d * factor).roundToDouble() / factor;
  }

  /// The visible value (decision AN): "2.1 cm² smaller", "4.0% larger",
  /// "approx. 2.1 cm² smaller", "No change" or "—". Words carry the
  /// direction (with the arrow icon), so there's no sign.
  String get valueText {
    final rounded = _rounded;
    if (rounded == null) return kMissingNumber;
    if (rounded == 0) return noChangeLabel;
    final magnitude = switch (unit) {
      DeltaUnit.cm2 => formatArea(rounded.abs(), calibrated: true),
      DeltaUnit.px2 => formatArea(rounded.abs(), calibrated: false),
      DeltaUnit.percent => formatPercent(rounded.abs(), signed: false),
    };
    final text = '$magnitude ${rounded < 0 ? 'smaller' : 'larger'}';
    return approximate ? '$kApproxPrefix $text' : text;
  }

  /// What screen readers hear.
  String get semanticsLabel {
    final rounded = _rounded;
    final tail = suffix == null ? '' : ' $suffix';
    if (rounded == null) return 'Area change not available';
    if (rounded == 0) return '$noChangeLabel in area$tail';
    final magnitude = switch (unit) {
      DeltaUnit.cm2 => formatArea(rounded.abs(), calibrated: true),
      DeltaUnit.px2 => formatArea(rounded.abs(), calibrated: false),
      DeltaUnit.percent => formatPercent(rounded.abs(), signed: false),
    };
    final about = approximate ? 'approximately ' : '';
    return 'Area $about$magnitude ${rounded < 0 ? 'smaller' : 'larger'}$tail';
  }

  @override
  Widget build(BuildContext context) {
    final rounded = _rounded;
    final (StatusTone tone, IconData icon) = switch (rounded) {
      null => (StatusTone.neutral, Icons.remove),
      0 => (StatusTone.neutral, Icons.trending_flat),
      < 0 => (StatusTone.success, Icons.arrow_downward),
      _ => (StatusTone.danger, Icons.arrow_upward),
    };
    final (fill, foreground) = StatusChip.colorsFor(tone);
    final isChip = style == DeltaStyle.chip;

    final content = Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(icon, size: 16, color: foreground),
          ),
          const WidgetSpan(child: SizedBox(width: AppSpacing.xs)),
          TextSpan(
            text: valueText,
            style: AppTypography.labelMd.copyWith(color: foreground),
          ),
          if (suffix != null)
            TextSpan(
              text: ' $suffix',
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
        ],
      ),
    );

    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: isChip
          ? DecoratedBox(
              // 1px outline in the chip's tone (decision AN).
              decoration: BoxDecoration(
                color: fill,
                borderRadius: AppRadii.fullAll,
                border: Border.all(color: StatusChip.borderFor(tone)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: content,
              ),
            )
          : content,
    );
  }
}
