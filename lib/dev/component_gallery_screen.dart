import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Debug-only gallery. Run with `flutter run -t lib/dev/main_gallery.dart`.
/// Never linked from the app. Sample data lives here and nowhere else.
///
/// Batch 0: theme tokens only. Each component batch adds a section with all
/// variants and states (loading, empty, error, long text where relevant).
class ComponentGalleryScreen extends StatelessWidget {
  const ComponentGalleryScreen({super.key});

  static const List<(String, Color)> _swatches = [
    ('canvas', AppColors.canvas),
    ('surface', AppColors.surface),
    ('surfaceSubtle', AppColors.surfaceSubtle),
    ('surfaceSelected', AppColors.surfaceSelected),
    ('primary', AppColors.primary),
    ('primaryPressed', AppColors.primaryPressed),
    ('textHeading', AppColors.textHeading),
    ('textBody', AppColors.textBody),
    ('textSecondary', AppColors.textSecondary),
    ('textDisabled', AppColors.textDisabled),
    ('border', AppColors.border),
    ('borderInput', AppColors.borderInput),
    ('divider', AppColors.divider),
    ('success', AppColors.success),
    ('successBg', AppColors.successBg),
    ('warning', AppColors.warning),
    ('warningBg', AppColors.warningBg),
    ('danger', AppColors.danger),
    ('dangerBg', AppColors.dangerBg),
    ('dangerBorder', AppColors.dangerBorder),
    ('tissueGranulation', AppColors.tissueGranulation),
    ('tissueSlough', AppColors.tissueSlough),
    ('tissueNecrotic', AppColors.tissueNecrotic),
    ('overlayHealed', AppColors.overlayHealed),
    ('overlayRemaining', AppColors.overlayRemaining),
    ('chartGrid', AppColors.chartGrid),
    ('measureLine', AppColors.measureLine),
    ('measurePoint', AppColors.measurePoint),
  ];

  static const List<(String, TextStyle)> _typeScale = [
    ('headlineLg 30', AppTypography.headlineLg),
    ('headlineMd 24', AppTypography.headlineMd),
    ('headlineSm 20', AppTypography.headlineSm),
    ('titleMd 17', AppTypography.titleMd),
    ('bodyLg 16', AppTypography.bodyLg),
    ('bodyMd 15', AppTypography.bodyMd),
    ('bodySm 14', AppTypography.bodySm),
    ('metricDisplay 28', AppTypography.metricDisplay),
    ('button 15', AppTypography.button),
    ('labelMd 14', AppTypography.labelMd),
    ('LABELSM 12 (AXIS / NAV / OVERLINE ONLY)', AppTypography.labelSm),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Component gallery')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        children: [
          const _SectionTitle('Colours'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [for (final (name, color) in _swatches) _Swatch(name, color)],
          ),
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Type scale'),
          for (final (name, style) in _typeScale)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.smd),
              child: Text(name, style: style.copyWith(color: AppColors.textBody)),
            ),
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Theme defaults'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ElevatedButton(onPressed: () {}, child: const Text('Elevated')),
              const ElevatedButton(onPressed: null, child: Text('Disabled')),
              OutlinedButton(onPressed: () {}, child: const Text('Outlined')),
              TextButton(onPressed: () {}, child: const Text('Text')),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const TextField(decoration: InputDecoration(labelText: 'Text field', hintText: 'Hint')),
          const SizedBox(height: AppSpacing.md),
          const TextField(
            decoration: InputDecoration(labelText: 'With error', errorText: 'Error message'),
          ),
          const SizedBox(height: AppSpacing.md),
          const _SwitchDemo(),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton(
                onPressed: () => showDatePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                ),
                child: const Text('Date picker'),
              ),
              OutlinedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Dialog title'),
                    content: const Text('Dialog body text at 15px.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Dialog'),
              ),
              OutlinedButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('SnackBar message'),
                    action: SnackBarAction(label: 'Undo', onPressed: () {}),
                  ),
                ),
                child: const Text('SnackBar'),
              ),
              OutlinedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (_) => const SizedBox(
                    height: 200,
                    child: Center(child: Text('Bottom sheet')),
                  ),
                ),
                child: const Text('Bottom sheet'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.smd),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hex = color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
    return SizedBox(
      width: 104,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: AppColors.border),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(name, style: AppTypography.bodySm.copyWith(color: AppColors.textBody)),
          Text('#$hex', style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _SwitchDemo extends StatefulWidget {
  const _SwitchDemo();

  @override
  State<_SwitchDemo> createState() => _SwitchDemoState();
}

class _SwitchDemoState extends State<_SwitchDemo> {
  bool _on = true;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Switch(value: _on, onChanged: (v) => setState(() => _on = v)),
          const SizedBox(width: AppSpacing.sm),
          Text(_on ? 'On' : 'Off'),
        ],
      );
}
