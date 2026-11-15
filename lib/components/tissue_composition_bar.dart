import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/tissue_legend.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Which tissue bar (component_inventory.md C26).
enum TissueBarVariant {
  /// Bar + legend with percentages (Latest, comparison result).
  full,

  /// One row: date and optional tag, a mini bar, and all three
  /// percentages with their tissue names (wrapping at large text). No
  /// headline number, so it can't read as a healing score (decision AO).
  compact,
}

/// Whether a check has a tissue breakdown. `bestK == 1` (one tissue type)
/// is a real result and is shown as normal (decision AO).
enum TissueDataState { normal, notAvailable }

/// A stacked tissue bar (C26, decision AO): no text inside the bar; every
/// value is in the legend; segments under 5% are a ≥3pt sliver; 0% isn't
/// drawn; each segment has a thin darker outline.
class TissueCompositionBar extends StatefulWidget {
  const TissueCompositionBar({
    super.key,
    required this.granulationPercent,
    required this.sloughPercent,
    required this.necroticPercent,
    this.state = TissueDataState.normal,
    this.variant = TissueBarVariant.full,
    this.dateLabel,
    this.tag,
  });

  final double granulationPercent;
  final double sloughPercent;
  final double necroticPercent;
  final TissueDataState state;
  final TissueBarVariant variant;

  /// Compact row only, e.g. "14 Oct".
  final String? dateLabel;

  /// Compact row only, e.g. a "Latest" chip.
  final Widget? tag;

  static const String notAvailableText = "Tissue breakdown isn't available for this check.";
  static const double minSliver = 3;
  static const double fullHeight = 16;
  static const double compactHeight = 12;

  /// Segment widths for [width] (granulation, slough, necrotic): proportional,
  /// but any value above 0 gets at least [minSliver]; 0 gets nothing.
  static List<double> segmentWidths(List<double> percents, double width) {
    final clean = [for (final p in percents) (p.isNaN || p < 0) ? 0.0 : p];
    final total = clean.fold<double>(0, (a, b) => a + b);
    if (total <= 0 || width <= 0) return List.filled(clean.length, 0);
    final raw = [for (final p in clean) p / total * width];
    final small = [for (final w in raw) w > 0 && w < minSliver];
    final fixed = [for (var i = 0; i < raw.length; i++) if (small[i]) minSliver].fold<double>(0, (a, b) => a + b);
    final bigTotal = [for (var i = 0; i < raw.length; i++) if (!small[i]) raw[i]].fold<double>(0, (a, b) => a + b);
    final scale = bigTotal <= 0 ? 0.0 : (width - fixed) / bigTotal;
    return [for (var i = 0; i < raw.length; i++) small[i] ? minSliver : raw[i] * scale];
  }

  List<double> get _percents => [granulationPercent, sloughPercent, necroticPercent];

  /// Short names for the compact row (the legend uses the full labels).
  static const List<String> compactNames = ['Granulation', 'Slough', 'Necrotic'];

  /// What screen readers hear for the breakdown.
  String get semanticsLabel {
    if (state == TissueDataState.notAvailable) return notAvailableText;
    final r = roundPercentsTo100(_percents);
    return [
      for (var i = 0; i < 3; i++) '${TissueType.values[i].label} ${r[i]}%',
    ].join(', ');
  }

  @override
  State<TissueCompositionBar> createState() => _TissueCompositionBarState();
}

class _TissueCompositionBarState extends State<TissueCompositionBar> {
  Widget _bar(double height) => ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final widths = TissueCompositionBar.segmentWidths(widget._percents, constraints.maxWidth);
            return ClipRRect(
              borderRadius: AppRadii.fullAll,
              child: Container(
                height: height,
                color: AppColors.surfaceSubtle,
                child: Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      if (widths[i] > 0)
                        Container(
                          width: widths[i],
                          decoration: BoxDecoration(
                            color: TissueType.values[i].color,
                            border: Border.all(color: TissueType.values[i].edge, width: 1),
                          ),
                        ),
                  ],
                ),
              ),
            );
          },
        ),
      );

  Widget _notAvailable() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.help_outline, size: 18, color: AppColors.textSecondary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              TissueCompositionBar.notAvailableText,
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final legend = TissueLegend(
      granulation: w.granulationPercent,
      slough: w.sloughPercent,
      necrotic: w.necroticPercent,
    );

    if (w.variant == TissueBarVariant.full) {
      if (w.state == TissueDataState.notAvailable) return _notAvailable();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _bar(TissueCompositionBar.fullHeight),
          const SizedBox(height: AppSpacing.smd),
          legend,
        ],
      );
    }

    // Compact row: date / tag, mini bar, three named percentages.
    final header = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (w.dateLabel != null)
          Text(w.dateLabel!, style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w600)),
        ?w.tag,
      ],
    );

    if (w.state == TissueDataState.notAvailable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [header, const SizedBox(height: AppSpacing.xs), _notAvailable()],
      );
    }

    final rounded = roundPercentsTo100(w._percents);
    return Semantics(
      label: '${w.dateLabel == null ? '' : '${w.dateLabel}, '}${w.semanticsLabel}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          const SizedBox(height: AppSpacing.sm),
          _bar(TissueCompositionBar.compactHeight),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              // One rich text per item (swatch inline), so a long item wraps
              // within itself at large text instead of overflowing.
              for (var i = 0; i < 3; i++)
                Text.rich(
                  TextSpan(children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(right: AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: TissueType.values[i].color,
                          shape: BoxShape.circle,
                          border: Border.all(color: TissueType.values[i].edge),
                        ),
                      ),
                    ),
                    TextSpan(text: '${TissueCompositionBar.compactNames[i]} ${rounded[i]}%'),
                  ]),
                  style: AppTypography.bodySm.copyWith(color: AppColors.textBody),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
