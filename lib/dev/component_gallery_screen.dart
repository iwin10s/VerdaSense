import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Debug-only gallery. Run with `flutter run -t lib/dev/main_gallery.dart`.
/// Never linked from the app. Sample data lives here and nowhere else.
///
/// Every component appears with all variants and states (loading, empty,
/// error, long text where relevant). Controls: text scale (system / 1.0 /
/// 1.3 / 2.0) and a 360px frame for overflow checks on small phones.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  /// null = follow the system / surrounding MediaQuery.
  double? _textScale;
  bool _frame360 = false;

  static const List<(String, double?)> _scales = [
    ('System', null),
    ('1.0', 1.0),
    ('1.3', 1.3),
    ('2.0', 2.0),
  ];

  @override
  Widget build(BuildContext context) {
    Widget body = ListView(
      padding: const EdgeInsets.all(AppSpacing.pageMargin),
      children: const [
        _ButtonSection(),
        _CardSection(),
        _SectionHeaderSection(),
        _IconTileSection(),
        _ThemeSections(),
      ],
    );

    if (_frame360) {
      body = Center(
        child: SizedBox(
          width: 360,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.danger),
            ),
            child: body,
          ),
        ),
      );
    }

    if (_textScale != null) {
      body = MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(_textScale!)),
        child: body,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Component gallery'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                const Text('Text scale'),
                const SizedBox(width: AppSpacing.sm),
                for (final (label, value) in _scales) ...[
                  ChoiceChip(
                    label: Text(label),
                    selected: _textScale == value,
                    onSelected: (_) => setState(() => _textScale = value),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                const SizedBox(width: AppSpacing.md),
                FilterChip(
                  label: const Text('360px frame'),
                  selected: _frame360,
                  onSelected: (v) => setState(() => _frame360 = v),
                ),
              ],
            ),
          ),
        ),
      ),
      body: body,
    );
  }
}

/// Section wrapper: heading (using SectionHeader itself) + spaced children.
class _GallerySection extends StatelessWidget {
  const _GallerySection(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title),
        const SizedBox(height: AppSpacing.smd),
        for (final c in children) ...[
          c,
          const SizedBox(height: AppSpacing.smd),
        ],
      ],
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      SectionHeader(title: text, style: SectionHeaderStyle.overline);
}

void _noop() {}

// ---------------------------------------------------------------- AppButton

class _ButtonSection extends StatelessWidget {
  const _ButtonSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppButton', [
      for (final size in AppButtonSize.values) ...[
        _Label('Variants · ${size.name}'),
        for (final v in AppButtonVariant.values)
          AppButton(
            label: _variantLabel(v),
            variant: v,
            size: size,
            onPressed: _noop,
          ),
      ],
      const _Label('Disabled'),
      for (final v in AppButtonVariant.values)
        AppButton(
          label: '${_variantLabel(v)} (disabled)',
          variant: v,
          onPressed: null,
        ),
      const _Label('Loading'),
      for (final v in AppButtonVariant.values)
        AppButton(
          label: 'Saving',
          variant: v,
          isLoading: true,
          onPressed: _noop,
        ),
      const _Label('Icons'),
      const AppButton(
        label: 'New wound check',
        leading: Icon(Icons.photo_camera_outlined),
        onPressed: _noop,
      ),
      const AppButton(
        label: 'Done',
        trailing: Icon(Icons.arrow_forward),
        onPressed: _noop,
      ),
      const AppButton(
        label: 'Add to calendar',
        variant: AppButtonVariant.secondary,
        leading: Icon(Icons.event_outlined),
        onPressed: _noop,
      ),
      const _Label('Long label (wraps, never truncates)'),
      const AppButton(
        label: 'Add this appointment to my phone calendar so I get a reminder',
        variant: AppButtonVariant.secondary,
        leading: Icon(Icons.event_outlined),
        onPressed: _noop,
      ),
      const _Label('expand: false'),
      const Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          AppButton(
            label: 'Retry',
            expand: false,
            size: AppButtonSize.compact,
            onPressed: _noop,
          ),
          AppButton(
            label: 'Book',
            expand: false,
            size: AppButtonSize.compact,
            variant: AppButtonVariant.tonal,
            onPressed: _noop,
          ),
          AppButton(
            label: 'Back to home',
            expand: false,
            variant: AppButtonVariant.text,
            onPressed: _noop,
          ),
        ],
      ),
    ]);
  }

  static String _variantLabel(AppButtonVariant v) => switch (v) {
    AppButtonVariant.primary => 'Primary',
    AppButtonVariant.secondary => 'Secondary',
    AppButtonVariant.tonal => 'Edit profile (tonal)',
    AppButtonVariant.text => 'Text',
    AppButtonVariant.destructive => 'Cancel appointment',
  };
}

// ------------------------------------------------------------------ AppCard

class _CardSection extends StatelessWidget {
  const _CardSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppCard', [
      for (final v in AppCardVariant.values)
        for (final p in AppCardPadding.values)
          AppCard(
            variant: v,
            padding: p,
            child: Text(
              '${v.name} · padding ${p.name}',
              style: AppTypography.bodyMd,
            ),
          ),
      const _Label('Tappable (ripple + button semantics)'),
      AppCard(
        onTap: _noop,
        semanticLabel: 'Left leg, open wound details',
        child: const Row(
          children: [
            IconTile(icon: Icons.healing_outlined),
            SizedBox(width: AppSpacing.smd),
            Expanded(child: Text('Left leg', style: AppTypography.titleMd)),
            Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
      const _Label('Selected, indicator off (child shows its own tick)'),
      const AppCard(
        variant: AppCardVariant.selected,
        showSelectedIndicator: false,
        child: Row(
          children: [
            Icon(Icons.check, color: AppColors.primary),
            SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Record A · 16 Sep 2026',
                style: AppTypography.bodyMd,
              ),
            ),
          ],
        ),
      ),
      const _Label('Long content'),
      const AppCard(
        padding: AppCardPadding.lg,
        child: Text(
          'Changes are measured from your photos. Ask your clinic about healing. '
          'This card grows with its content and with larger text sizes, and never '
          'clips or overflows on narrow phones.',
          style: AppTypography.bodyMd,
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------------ SectionHeader

class _SectionHeaderSection extends StatelessWidget {
  const _SectionHeaderSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('SectionHeader', [
      const SectionHeader(title: 'Monitored wounds'),
      const SectionHeader(
        title: 'Monitored wounds',
        trailingText: '2 active sites',
      ),
      const SectionHeader(
        title: 'Progress history',
        actionLabel: 'View all',
        onAction: _noop,
      ),
      const SectionHeader(
        title:
            'Recent progress history for the left lower leg wound since surgery',
        actionLabel: 'View all',
        onAction: _noop,
      ),
      const SectionHeader(
        title:
            'Recent progress history for the left lower leg wound since surgery',
        trailingText: '12 total records',
      ),
      const SectionHeader(
        title: 'Personal details',
        style: SectionHeaderStyle.overline,
      ),
      const SectionHeader(
        title: 'Select capture method',
        style: SectionHeaderStyle.overline,
        icon: Icons.photo_camera_outlined,
      ),
      const SectionHeader(
        title: 'Your wounds',
        trailing: Icon(Icons.info_outline, color: AppColors.textSecondary),
      ),
    ]);
  }
}

// ----------------------------------------------------------------- IconTile

class _IconTileSection extends StatelessWidget {
  const _IconTileSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('IconTile', [
      for (final size in IconTileSize.values) ...[
        _Label('Size ${size.name}'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final tone in IconTileTone.values)
              IconTile(icon: Icons.healing_outlined, size: size, tone: tone),
          ],
        ),
      ],
      const _Label('Labelled (read by screen readers)'),
      const Row(
        children: [
          IconTile(
            icon: Icons.medical_services_outlined,
            semanticLabel: 'Clinic note',
          ),
          SizedBox(width: AppSpacing.smd),
          Expanded(
            child: Text('From your clinic', style: AppTypography.titleMd),
          ),
        ],
      ),
    ]);
  }
}

// ------------------------------------------------------------- Theme tokens

class _ThemeSections extends StatelessWidget {
  const _ThemeSections();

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Colours'),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (name, color) in _swatches) _Swatch(name, color),
          ],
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
        const TextField(
          decoration: InputDecoration(
            labelText: 'Text field',
            hintText: 'Hint',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const TextField(
          decoration: InputDecoration(
            labelText: 'With error',
            errorText: 'Error message',
          ),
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
    final hex = color
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2)
        .toUpperCase();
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
          Text(
            name,
            style: AppTypography.bodySm.copyWith(color: AppColors.textBody),
          ),
          Text(
            '#$hex',
            style: AppTypography.bodySm.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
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
