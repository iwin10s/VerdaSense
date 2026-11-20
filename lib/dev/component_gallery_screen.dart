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
        _TextFieldSection(),
        _StateViewSection(),
        _InfoBannerSection(),
        _BrandMarkSection(),
        _TopBarSection(),
        _BottomNavSection(),
        _SheetSection(),
        _DialogSection(),
        _StatusChipSection(),
        _AreaTrendSection(),
        _ReviewChipSection(),
        _AreaDeltaSection(),
        _AvatarSection(),
        _SegmentedSection(),
        _ListRowSection(),
        _ThumbnailSection(),
        _MetricValueSection(),
        _WoundSizeChartSection(),
        _CheckListRowSection(),
        _DoctorNoteSection(),
        _TissueSection(),
        _ImageFrameSection(),
        _SelectChipSection(),
        _StatTileSection(),
        _StepProgressHeaderSection(),
        _ProcessingStepListSection(),
        _AppointmentCardSection(),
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

// ------------------------------------------------------------ AppTextField

class _TextFieldSection extends StatefulWidget {
  const _TextFieldSection();

  @override
  State<_TextFieldSection> createState() => _TextFieldSectionState();
}

class _TextFieldSectionState extends State<_TextFieldSection> {
  final _formKey = GlobalKey<FormState>();
  final _empty = TextEditingController();
  final _filled = TextEditingController(text: 'wingteng@example.com');
  final _password = TextEditingController(text: 'CareRecovery2026!');
  final _error = TextEditingController(text: 'wingteng@example.com');
  final _validated = TextEditingController();
  final _disabled = TextEditingController(text: 'Not editable');
  final _dob = TextEditingController(text: '18 Aug 1985');
  final _long = TextEditingController();
  final _notesEmpty = TextEditingController();
  final _notes = TextEditingController(
      text: 'Itchy since Monday. A little more fluid on the dressing this morning, no smell. Pain about 3 out of 10.');

  @override
  void dispose() {
    for (final c in [
      _notesEmpty,
      _notes,
      _empty,
      _filled,
      _password,
      _error,
      _validated,
      _disabled,
      _dob,
      _long,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppTextField', [
      AppTextField(
        controller: _empty,
        label: 'Email',
        hint: 'name@example.com',
      ),
      AppTextField(
        controller: _filled,
        label: 'Email',
        keyboardType: TextInputType.emailAddress,
      ),
      AppTextField(
        controller: _password,
        label: 'Password',
        kind: AppTextFieldKind.password,
        labelTrailing: TextButton(
          onPressed: _noop,
          child: const Text('Forgot password?'),
        ),
      ),
      AppTextField(
        controller: _error,
        label: 'Password',
        kind: AppTextFieldKind.password,
        errorText: 'Incorrect email or password',
      ),
      Form(
        key: _formKey,
        child: AppTextField(
          controller: _validated,
          label: 'Full name (validator)',
          hint: 'Leave empty and tap Validate',
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Enter your full name' : null,
        ),
      ),
      AppButton(
        label: 'Validate',
        variant: AppButtonVariant.secondary,
        size: AppButtonSize.compact,
        expand: false,
        onPressed: () => _formKey.currentState?.validate(),
      ),
      AppTextField(controller: _disabled, label: 'Disabled', enabled: false),
      AppTextField(
        controller: _dob,
        label: 'Date of birth (read-only)',
        readOnly: true,
        onTap: _noop,
        suffix: const Icon(Icons.calendar_today_outlined),
      ),
      AppTextField(
        controller: _long,
        label: 'Email address for your recovery link',
        hint: 'name@example.com',
        prefix: const Icon(Icons.mail_outline),
        helperText:
            'Make sure you have access to this inbox to receive your recovery link. It can take a few minutes to arrive.',
      ),
      AppTextField(
        controller: _long,
        label: 'Long error',
        errorText:
            'This email address is already registered. Sign in instead, or use a different email address.',
      ),
      const _Label('Multi-line with a character limit (empty, then long text)'),
      AppTextField(
        controller: _notesEmpty,
        label: 'Notes (optional)',
        hint: 'Anything you noticed, e.g. pain, smell or more fluid',
        minLines: 2,
        maxLines: 5,
        maxLength: 500,
        keyboardType: TextInputType.multiline,
      ),
      AppTextField(
        controller: _notes,
        label: 'Notes (optional)',
        minLines: 2,
        maxLines: 5,
        maxLength: 500,
        keyboardType: TextInputType.multiline,
      ),
    ]);
  }
}

// --------------------------------------------------------------- StateView

class _StateViewSection extends StatelessWidget {
  const _StateViewSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('StateView', [
      const _Label('Inline · loading'),
      const AppCard(
        child: StateView(
          kind: StateViewKind.loading,
          title: 'Loading your wounds…',
        ),
      ),
      const _Label('Inline · empty, wrapped in AppCard by the screen'),
      const AppCard(
        padding: AppCardPadding.lg,
        child: StateView(
          kind: StateViewKind.empty,
          icon: Icons.photo_camera_outlined,
          title: 'Start tracking your wound',
          message:
              'Take a photo and VerdaSense will measure the wound area and track changes over time.',
          actionLabel: 'Take first photo',
          onAction: _noop,
        ),
      ),
      const _Label('Inline · empty, no card'),
      const StateView(
        kind: StateViewKind.empty,
        icon: Icons.history,
        title: 'No past appointments',
        message: 'Past and cancelled appointments will appear here.',
      ),
      const _Label('Inline · error'),
      const StateView(
        kind: StateViewKind.error,
        title: "Couldn't load your checks",
        message: 'Check your internet connection and try again.',
        actionLabel: 'Try again',
        onAction: _noop,
      ),
      const _Label('Full page · error, bounded height (500)'),
      const SizedBox(
        height: 500,
        child: StateView(
          kind: StateViewKind.error,
          layout: StateViewLayout.fullPage,
          icon: Icons.no_photography_outlined,
          title: "We couldn't read this photo clearly",
          details: InfoBanner(
            tone: InfoBannerTone.neutral,
            icon: Icons.light_mode_outlined,
            message:
                'Try better lighting and keep the reference object in view.',
          ),
          actionLabel: 'Retake photo',
          onAction: _noop,
          secondaryActionLabel: 'Back to home',
          onSecondaryAction: _noop,
        ),
      ),
      const _Label('Full page · loading, bounded height (300)'),
      const SizedBox(
        height: 300,
        child: StateView(
          kind: StateViewKind.loading,
          layout: StateViewLayout.fullPage,
          title: 'Loading…',
        ),
      ),
      const _Label('Full page · inside a scroll view (unbounded height)'),
      const StateView(
        kind: StateViewKind.empty,
        layout: StateViewLayout.fullPage,
        title: 'No wounds yet',
        message:
            'This full-page state sits directly in the gallery ListView. It uses its natural height '
            'instead of filling the screen, so it never throws inside scrollable parents.',
        actionLabel: 'New wound check',
        onAction: _noop,
      ),
    ]);
  }
}

// -------------------------------------------------------------- InfoBanner

class _InfoBannerSection extends StatelessWidget {
  const _InfoBannerSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('InfoBanner', [
      for (final tone in InfoBannerTone.values)
        InfoBanner(
          tone: tone,
          message: '${tone.name} banner with its own icon.',
        ),
      const InfoBanner(
        tone: InfoBannerTone.warning,
        title: 'Emergency?',
        message:
            "Go to the nearest emergency department. Don't wait for an appointment.",
      ),
      const InfoBanner(
        tone: InfoBannerTone.neutral,
        message: 'Measured by AI. Ask your clinic if you\'re unsure.',
      ),
      const InfoBanner(
        message: 'Select two records to compare.',
        trailing: AppButton(
          label: 'Capture now',
          size: AppButtonSize.compact,
          variant: AppButtonVariant.tonal,
          expand: false,
          onPressed: _noop,
        ),
      ),
      const InfoBanner(
        tone: InfoBannerTone.info,
        message:
            'Changes are measured from your photos. Ask your clinic about healing. This longer message '
            'wraps over several lines on narrow phones and at larger text sizes without overflowing.',
      ),
      const _Label('Caption'),
      const InfoBanner(
        layout: InfoBannerLayout.caption,
        icon: Icons.lock_outline,
        message: 'Your health data is private and encrypted.',
      ),
      const InfoBanner(
        layout: InfoBannerLayout.caption,
        tone: InfoBannerTone.neutral,
        message: 'Leave this screen open while the analysis is running.',
      ),
    ]);
  }
}

// --------------------------------------------------------------- BrandMark

class _BrandMarkSection extends StatelessWidget {
  const _BrandMarkSection();

  @override
  Widget build(BuildContext context) {
    return const _GallerySection('BrandMark', [
      _Label('Stacked with tagline'),
      BrandMark(tagline: 'Wound Care Monitoring'),
      _Label('Stacked without tagline'),
      BrandMark(),
      _Label('Inline (top bar)'),
      Align(
        alignment: Alignment.centerLeft,
        child: BrandMark(layout: BrandMarkLayout.inline),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- AppTopBar

class _TopBarSection extends StatelessWidget {
  const _TopBarSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppTopBar', [
      const _Label('Brand (Home)'),
      const AppTopBar.brand(),
      const _Label('Title (tab root)'),
      const AppTopBar.title(title: 'Appointments'),
      const _Label('Title with an action'),
      AppTopBar.title(
        title: 'Wounds',
        actions: [
          AppButton(
            label: 'New wound',
            onPressed: _noop,
            variant: AppButtonVariant.tonal,
            size: AppButtonSize.compact,
            expand: false,
            leading: const Icon(Icons.add),
          ),
        ],
      ),
      const _Label('Detail with subtitle'),
      const AppTopBar.detail(
        title: 'Left leg',
        subtitle: '14 Oct 2026, 10:30 AM',
        onBack: _noop,
      ),
      const _Label('Detail without subtitle'),
      const AppTopBar.detail(title: 'Book appointment', onBack: _noop),
      const _Label('Long title (ellipsis)'),
      const AppTopBar.detail(
        title: 'Right forearm, inner side near the elbow crease',
        subtitle: '14 Oct 2026, 10:30 AM',
        onBack: _noop,
      ),
    ]);
  }
}

// ------------------------------------------------------------- AppBottomNav

class _BottomNavSection extends StatefulWidget {
  const _BottomNavSection();

  @override
  State<_BottomNavSection> createState() => _BottomNavSectionState();
}

class _BottomNavSectionState extends State<_BottomNavSection> {
  int _index = 0;

  static const _items = [
    AppNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home'),
    AppNavItem(icon: Icons.healing_outlined, activeIcon: Icons.healing, label: 'Wounds'),
    AppNavItem(icon: Icons.event_outlined, activeIcon: Icons.event, label: 'Appointments'),
    AppNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppBottomNav', [
      _Label('Tappable (index $_index)'),
      AppBottomNav(
        items: _items,
        currentIndex: _index,
        onSelected: (i) => setState(() => _index = i),
      ),
      for (var i = 0; i < _items.length; i++) ...[
        _Label('${_items[i].label} active'),
        AppBottomNav(items: _items, currentIndex: i, onSelected: (_) {}),
      ],
    ]);
  }
}

/// Opens a modal with the gallery's text scale (the modal route sits outside
/// the gallery body's MediaQuery override). The 360px frame doesn't apply.
Widget _withGalleryScale(BuildContext galleryContext, BuildContext modalContext, Widget child) {
  return MediaQuery(
    data: MediaQuery.of(modalContext).copyWith(
      textScaler: MediaQuery.textScalerOf(galleryContext),
    ),
    child: child,
  );
}

/// Draws a sheet body the way the modal route does, for inline previews.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.surface,
      borderRadius: AppRadii.sheetTop,
      border: Border.fromBorderSide(BorderSide(color: AppColors.border)),
    ),
    child: child,
  );
}

// ------------------------------------------------------------------ AppSheet

class _SheetSection extends StatefulWidget {
  const _SheetSection();

  @override
  State<_SheetSection> createState() => _SheetSectionState();
}

class _SheetSectionState extends State<_SheetSection> {
  final _email = TextEditingController(text: 'wingteng@example.com');
  final _previewEmail = TextEditingController(text: 'wingteng@example.com');

  @override
  void dispose() {
    _email.dispose();
    _previewEmail.dispose();
    super.dispose();
  }

  Widget _resetSheet(BuildContext sheetContext, TextEditingController controller) {
    return AppSheet(
      title: 'Reset password',
      subtitle: "We'll email you a reset link.",
      primaryAction: AppButton(
        label: 'Send reset link',
        onPressed: () => Navigator.maybePop(sheetContext),
      ),
      secondaryAction: AppButton(
        label: 'Cancel',
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.maybePop(sheetContext),
      ),
      child: AppTextField(
        controller: controller,
        label: 'Email',
        hint: 'name@example.com',
        helperText: 'Make sure you can open this inbox to get the reset link.',
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
      ),
    );
  }

  Widget _longSheet() {
    return AppSheet(
      title: 'Select a wound image',
      subtitle: 'Choose the check to compare with.',
      child: Column(
        children: [
          for (var i = 1; i <= 24; i++)
            SizedBox(
              height: AppSpacing.minTouchTarget,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Check $i · ${i + 1} Oct 2026',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppSheet', [
      const _Label('Open as modal (tap the field to test the keyboard)'),
      AppButton(
        label: 'Open reset password sheet',
        variant: AppButtonVariant.secondary,
        onPressed: () => showAppSheet<void>(
          context: context,
          builder: (c) => _withGalleryScale(context, c, _resetSheet(c, _email)),
        ),
      ),
      AppButton(
        label: 'Open long scrolling sheet',
        variant: AppButtonVariant.secondary,
        onPressed: () => showAppSheet<void>(
          context: context,
          builder: (c) => _withGalleryScale(context, c, _longSheet()),
        ),
      ),
      const _Label('Inline preview'),
      _SheetFrame(_resetSheet(context, _previewEmail)),
      const _Label('Inline preview: no handle, no actions'),
      const _SheetFrame(
        AppSheet(
          title: 'Choose a wound site',
          showHandle: false,
          child: Text('Picker rows go here.'),
        ),
      ),
    ]);
  }
}

// ----------------------------------------------------------------- AppDialog

class _DialogSection extends StatefulWidget {
  const _DialogSection();

  @override
  State<_DialogSection> createState() => _DialogSectionState();
}

class _DialogSectionState extends State<_DialogSection> {
  final _length = TextEditingController();
  final _previewLength = TextEditingController(text: '0');

  @override
  void dispose() {
    _length.dispose();
    _previewLength.dispose();
    super.dispose();
  }

  Widget _booked(BuildContext c) => AppDialog(
    tone: AppDialogTone.success,
    title: 'Appointment booked',
    showClose: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          variant: AppCardVariant.subtle,
          child: Column(
            children: [
              const StatTile(icon: Icons.calendar_today_outlined, value: 'Fri, 23 Oct 2026', detail: '10:30 AM'),
              const SizedBox(height: AppSpacing.smd),
              const StatTile(
                icon: Icons.location_on_outlined,
                value: 'Wound Care Clinic',
                detail: 'Outpatient Pavilion, Suite 204',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.smd),
        const InfoBanner(message: "We've sent a calendar invite to patient@example.com.", layout: InfoBannerLayout.caption),
      ],
    ),
    primaryAction: AppButton(label: 'Done', onPressed: () => Navigator.maybePop(c)),
  );

  /// Decision AP: "Add to calendar" only when the invite couldn't be sent.
  Widget _bookedInviteFailed(BuildContext c) => AppDialog(
    tone: AppDialogTone.success,
    title: 'Appointment booked',
    showClose: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppCard(
          variant: AppCardVariant.subtle,
          child: StatTile(icon: Icons.videocam_outlined, value: 'Fri, 23 Oct 2026', detail: '10:30 AM · Video call'),
        ),
        const SizedBox(height: AppSpacing.smd),
        const InfoBanner(message: "We couldn't send a calendar invite. Add it to your calendar instead.", tone: InfoBannerTone.neutral),
      ],
    ),
    primaryAction: AppButton(label: 'Done', onPressed: () => Navigator.maybePop(c)),
    secondaryAction: AppButton(
      label: 'Add to calendar',
      variant: AppButtonVariant.secondary,
      leading: const Icon(Icons.event_available),
      onPressed: _noop,
    ),
  );

  Widget _cancelAppointment(BuildContext c) => AppDialog(
    tone: AppDialogTone.destructive,
    title: 'Cancel appointment?',
    message: "This can't be undone.",
    primaryAction: AppButton(
      label: 'Cancel appointment',
      variant: AppButtonVariant.destructive,
      onPressed: () => Navigator.maybePop(c),
    ),
    secondaryAction: AppButton(
      label: 'Keep appointment',
      variant: AppButtonVariant.text,
      onPressed: () => Navigator.maybePop(c),
    ),
  );

  Widget _terms(BuildContext c) {
    var accepted = false;
    return StatefulBuilder(
      builder: (c, setState) => AppDialog(
        title: 'Terms & Medical Disclaimer',
        message: 'Please read and accept the following terms to continue.',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final line in _termsLines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(line, style: AppTypography.bodyMd.copyWith(color: AppColors.textBody)),
              ),
            CheckboxListTile(
              value: accepted,
              onChanged: (v) => setState(() => accepted = v ?? false),
              title: const Text('I accept the Terms of Use and Medical Disclaimer'),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
        primaryAction: AppButton(
          label: 'Accept & sign up',
          onPressed: accepted ? () => Navigator.maybePop(c) : null,
        ),
        secondaryAction: AppButton(
          label: 'Cancel',
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.maybePop(c),
        ),
      ),
    );
  }

  Widget _form(BuildContext c, TextEditingController controller, {String? error}) => AppDialog(
    title: 'Enter real-world length',
    message: 'How long is the line you drew, in centimetres?',
    content: AppTextField(
      controller: controller,
      label: 'Length (cm)',
      errorText: error,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    ),
    primaryAction: AppButton(label: 'OK', onPressed: () => Navigator.maybePop(c)),
    secondaryAction: AppButton(
      label: 'Cancel',
      variant: AppButtonVariant.text,
      onPressed: () => Navigator.maybePop(c),
    ),
  );

  static const _termsLines = [
    '• VerdaSense is a decision support tool, not a diagnostic tool.',
    '• Results must be checked by a healthcare professional.',
    '• The AI model may outline the wound or its tissue types incorrectly.',
    '• Photos and results may be used to retrain the model and improve accuracy.',
    '• In an emergency, go to the nearest emergency department. Do not wait for an appointment or a result in the app.',
    '• You can ask your clinic about any result shown in the app.',
    '• Keep your password private. You are responsible for activity on your account.',
    '• These terms may change. We will ask you to accept them again when they do.',
  ];

  void _open(WidgetBuilder builder, {bool barrierDismissible = true}) {
    showAppDialog<void>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (c) => _withGalleryScale(context, c, builder(c)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppDialog', [
      const _Label('Open as modal'),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final (label, builder, dismissible) in <(String, WidgetBuilder, bool)>[
            ('Booked (success)', _booked, true),
            ('Cancel appointment', _cancelAppointment, true),
            ('Terms (long)', _terms, false),
            ('Form', (c) => _form(c, _length), true),
          ])
            AppButton(
              label: label,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.compact,
              expand: false,
              onPressed: () => _open(builder, barrierDismissible: dismissible),
            ),
        ],
      ),
      const _Label('Inline: success with close'),
      _booked(context),
      const _Label('Inline: booked, invite failed (fallback button)'),
      _bookedInviteFailed(context),
      const _Label('Inline: destructive confirm'),
      _cancelAppointment(context),
      const _Label('Inline: standard, message only'),
      AppDialog(
        title: 'Sign out?',
        message: "You'll need your email and password to sign back in.",
        primaryAction: AppButton(label: 'Sign out', onPressed: _noop),
        secondaryAction: AppButton(label: 'Cancel', variant: AppButtonVariant.text, onPressed: _noop),
      ),
      const _Label('Inline: form with error'),
      _form(context, _previewLength, error: 'Enter a length greater than 0 cm'),
      const _Label('Inline: long terms (natural height here; scrolls as a modal)'),
      _terms(context),
      const _Label('Inline: long title'),
      AppDialog(
        tone: AppDialogTone.destructive,
        title: 'Remove this wound check and its tissue analysis from your history?',
        message: 'This removes the photo, the measured area and the tissue map.',
        primaryAction: AppButton(label: 'Remove check', variant: AppButtonVariant.destructive, onPressed: _noop),
        secondaryAction: AppButton(label: 'Keep check', variant: AppButtonVariant.text, onPressed: _noop),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- StatusChip

class _StatusChipSection extends StatelessWidget {
  const _StatusChipSection();

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> chips) => Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: chips,
        );
    return _GallerySection('StatusChip', [
      const _Label('Tones (md)'),
      row(const [
        StatusChip(label: 'Primary', icon: Icons.info_outline, tone: StatusTone.primary),
        StatusChip(label: 'Neutral', icon: Icons.info_outline),
        StatusChip(label: 'Success', icon: Icons.check_circle, tone: StatusTone.success),
        StatusChip(label: 'Warning', icon: Icons.schedule, tone: StatusTone.warning),
        StatusChip(label: 'Danger', icon: Icons.error_outline, tone: StatusTone.danger),
      ]),
      const _Label('Tones (sm)'),
      row(const [
        StatusChip(label: 'Primary', icon: Icons.info_outline, tone: StatusTone.primary, size: ChipSize.sm),
        StatusChip(label: 'Neutral', icon: Icons.info_outline, size: ChipSize.sm),
        StatusChip(label: 'Success', icon: Icons.check_circle, tone: StatusTone.success, size: ChipSize.sm),
        StatusChip(label: 'Warning', icon: Icons.schedule, tone: StatusTone.warning, size: ChipSize.sm),
        StatusChip(label: 'Danger', icon: Icons.error_outline, tone: StatusTone.danger, size: ChipSize.sm),
      ]),
      const _Label('Outlined (md, sm): 1px border in the tone'),
      row(const [
        StatusChip(label: 'Primary', icon: Icons.info_outline, tone: StatusTone.primary, outlined: true),
        StatusChip(label: 'Neutral', icon: Icons.info_outline, outlined: true),
        StatusChip(label: 'Success', icon: Icons.check_circle, tone: StatusTone.success, outlined: true),
        StatusChip(label: 'Warning', icon: Icons.schedule, tone: StatusTone.warning, outlined: true),
        StatusChip(label: 'Danger', icon: Icons.error_outline, tone: StatusTone.danger, outlined: true),
      ]),
      row(const [
        StatusChip(label: 'Primary', icon: Icons.info_outline, tone: StatusTone.primary, size: ChipSize.sm, outlined: true),
        StatusChip(label: 'Neutral', icon: Icons.info_outline, size: ChipSize.sm, outlined: true),
        StatusChip(label: 'Success', icon: Icons.check_circle, tone: StatusTone.success, size: ChipSize.sm, outlined: true),
        StatusChip(label: 'Warning', icon: Icons.schedule, tone: StatusTone.warning, size: ChipSize.sm, outlined: true),
        StatusChip(label: 'Danger', icon: Icons.error_outline, tone: StatusTone.danger, size: ChipSize.sm, outlined: true),
      ]),
      const _Label('Appointment statuses (as AppointmentCard shows them: sm, outlined)'),
      row([
        for (final status in AppointmentCardStatus.values)
          () {
            final (label, icon, tone) = AppointmentCard.statusLook(status);
            return StatusChip(label: label, icon: icon, tone: tone, size: ChipSize.sm, outlined: true);
          }(),
      ]),
      const _Label('Tags'),
      row(const [
        StatusChip(label: 'AI suggestion', icon: Icons.auto_awesome),
        StatusChip(label: 'Latest', icon: Icons.schedule, size: ChipSize.sm),
        StatusChip(label: 'Baseline', icon: Icons.flag_outlined, size: ChipSize.sm),
      ]),
      const _Label('Long label (wraps to 2 lines, then ellipsis)'),
      const StatusChip(
        label: 'Waiting for the clinic to confirm this appointment time and room before the visit',
        icon: Icons.schedule,
        tone: StatusTone.warning,
      ),
    ]);
  }
}

// ----------------------------------------------------------- AreaTrendBadge

class _AreaTrendSection extends StatelessWidget {
  const _AreaTrendSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AreaTrendBadge', [
      const _Label('All trends (md); not shown on screens until T-c'),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final trend in AreaTrend.values) AreaTrendBadge(trend: trend),
        ],
      ),
      const _Label('sm'),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final trend in AreaTrend.values)
            AreaTrendBadge(trend: trend, size: ChipSize.sm),
        ],
      ),
    ]);
  }
}

// ---------------------------------------------------------------- ReviewChip

class _ReviewChipSection extends StatelessWidget {
  const _ReviewChipSection();

  @override
  Widget build(BuildContext context) {
    return const _GallerySection('ReviewChip', [
      _Label('Reviewed, with a name'),
      Align(
        alignment: Alignment.centerLeft,
        child: ReviewChip(status: ReviewStatus.reviewed, doctorName: 'Tan Mei Ling'),
      ),
      _Label('Reviewed, no name'),
      Align(alignment: Alignment.centerLeft, child: ReviewChip(status: ReviewStatus.reviewed)),
      _Label('Awaiting review (what screens show until doctor review exists)'),
      Align(
        alignment: Alignment.centerLeft,
        child: ReviewChip(status: ReviewStatus.awaitingReview),
      ),
      _Label('md'),
      Align(
        alignment: Alignment.centerLeft,
        child: ReviewChip(
          status: ReviewStatus.reviewed,
          doctorName: 'Nurul Aina',
          size: ChipSize.md,
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------------- AreaDeltaChip

class _AreaDeltaSection extends StatelessWidget {
  const _AreaDeltaSection();

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> chips) => Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: chips,
        );
    return _GallerySection('AreaDeltaChip', [
      const _Label('cm²: smaller, larger, no change, not available'),
      row(const [
        AreaDeltaChip(delta: -2.1),
        AreaDeltaChip(delta: 1.3),
        AreaDeltaChip(delta: 0.02),
        AreaDeltaChip(delta: null),
      ]),
      const _Label('approximate (box-based change, T-c)'),
      row(const [
        AreaDeltaChip(delta: -2.1, approximate: true),
        AreaDeltaChip(delta: -240, unit: DeltaUnit.px2, approximate: true),
        AreaDeltaChip(delta: -2.1, approximate: true, suffix: 'since 7 Oct 2026'),
      ]),
      const _Label('px² (no scale set) and percent'),
      row(const [
        AreaDeltaChip(delta: -240, unit: DeltaUnit.px2),
        AreaDeltaChip(delta: 85, unit: DeltaUnit.px2),
        AreaDeltaChip(delta: -29.2, unit: DeltaUnit.percent),
        AreaDeltaChip(delta: 4, unit: DeltaUnit.percent),
      ]),
      const _Label('With suffix'),
      row(const [
        AreaDeltaChip(delta: -2.1, suffix: 'since 7 Oct 2026'),
        AreaDeltaChip(delta: -29.2, unit: DeltaUnit.percent, suffix: 'overall'),
      ]),
      const _Label('Inline (list rows)'),
      row(const [
        AreaDeltaChip(delta: -2.1, style: DeltaStyle.inline),
        AreaDeltaChip(delta: 1.3, style: DeltaStyle.inline),
        AreaDeltaChip(delta: 0, style: DeltaStyle.inline),
        AreaDeltaChip(delta: null, style: DeltaStyle.inline),
      ]),
      const _Label('Long suffix (wraps)'),
      const AreaDeltaChip(
        delta: -2.1,
        suffix: 'since the check on 7 Oct 2026, measured with the same scale',
      ),
    ]);
  }
}

// ----------------------------------------------------------------- AppAvatar

class _AvatarSection extends StatelessWidget {
  const _AvatarSection();

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> items) => Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: items,
        );
    return _GallerySection('AppAvatar', [
      const _Label('sm: initials, photo, no name, connector words, photo fails'),
      row(const [
        AppAvatar(name: 'Wing Teng'),
        AppAvatar(name: 'Pat', image: AssetImage('assets/icon/healingVision_icon.png')),
        AppAvatar(),
        AppAvatar(name: 'Muhammad bin Ali'),
        AppAvatar(name: 'Rajesh a/l Kumar'),
        AppAvatar(name: 'Tan Mei Ling', image: NetworkImage('https://invalid.example/none.jpg')),
      ]),
      const _Label('Tappable (top bar → Profile, 48px tap area)'),
      row([
        AppAvatar(name: 'Wing Teng', onTap: _noop, semanticLabel: 'Profile'),
      ]),
      const _Label('lg: Profile header with camera badge; no name'),
      row([
        AppAvatar(name: 'Wing Teng', size: AvatarSize.lg, onChangePhoto: _noop),
        const AppAvatar(size: AvatarSize.lg),
      ]),
    ]);
  }
}

// ---------------------------------------------------------- SegmentedControl

class _SegmentedSection extends StatefulWidget {
  const _SegmentedSection();

  @override
  State<_SegmentedSection> createState() => _SegmentedSectionState();
}

class _SegmentedSectionState extends State<_SegmentedSection> {
  int _tabs3 = 0;
  int _tabs2 = 0;
  int _pill = 0;
  int _overlay = 1;
  int _disabled = 0;

  @override
  Widget build(BuildContext context) {
    return _GallerySection('SegmentedControl', [
      const _Label('tabs, 3 options'),
      SegmentedControl(
        options: const [
          SegmentOption(label: 'Latest'),
          SegmentOption(label: 'Progress'),
          SegmentOption(label: 'Compare'),
        ],
        selectedIndex: _tabs3,
        onChanged: (i) => setState(() => _tabs3 = i),
      ),
      const _Label('tabs, 2 options'),
      SegmentedControl(
        options: const [SegmentOption(label: 'Upcoming'), SegmentOption(label: 'Past')],
        selectedIndex: _tabs2,
        onChanged: (i) => setState(() => _tabs2 = i),
      ),
      const _Label('pill with icons'),
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedControl(
          style: SegmentedStyle.pill,
          options: const [
            SegmentOption(label: 'Wound size', icon: Icons.straighten),
            SegmentOption(label: 'Tissue', icon: Icons.layers_outlined),
          ],
          selectedIndex: _pill,
          onChanged: (i) => setState(() => _pill = i),
        ),
      ),
      const _Label('overlay (Reference Zoom/Draw, over the photo)'),
      ColoredBox(
        color: AppColors.tissueNecrotic,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
          child: Center(
            child: SegmentedControl(
              style: SegmentedStyle.overlay,
              options: const [
                SegmentOption(label: 'Zoom', icon: Icons.zoom_in),
                SegmentOption(label: 'Draw', icon: Icons.edit),
              ],
              selectedIndex: _overlay,
              onChanged: (i) => setState(() => _overlay = i),
            ),
          ),
        ),
      ),
      const _Label('Disabled option; long labels'),
      SegmentedControl(
        options: const [
          SegmentOption(label: 'Outline of the wound'),
          SegmentOption(label: 'Tissue map', enabled: false),
          SegmentOption(label: 'Comparison overlay'),
        ],
        selectedIndex: _disabled,
        onChanged: (i) => setState(() => _disabled = i),
      ),
    ]);
  }
}

// ------------------------------------------------------------------- ListRow

class _ListRowSection extends StatelessWidget {
  const _ListRowSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('ListRow', [
      const _Label('ListRowGroup: values and a chevron row'),
      const ListRowGroup(children: [
        ListRow(leading: Icon(Icons.call), title: 'Phone', value: '+60 12-345 6789'),
        ListRow(leading: Icon(Icons.calendar_today), title: 'Date of birth', value: '18 Aug 1985'),
        ListRow(leading: Icon(Icons.location_on_outlined), title: 'Specialist Wound Care Clinic', onTap: _noop),
      ]),
      const _Label('IconTile leading + subtitle (Upload Step 1)'),
      const AppCard(
        padding: AppCardPadding.none,
        child: ListRow(
          leading: IconTile(icon: Icons.photo_camera, size: IconTileSize.lg),
          title: 'Take a photo',
          subtitle: 'Use the camera with a ruler or an object of known length',
          onTap: _noop,
        ),
      ),
      const _Label('WoundThumbnail leading'),
      const AppCard(
        padding: AppCardPadding.none,
        child: ListRow(
          leading: WoundThumbnail(imageUrl: null, semanticLabel: 'Wound photo, 14 Oct 2026'),
          title: '16 Sep vs 7 Oct 2026',
          onTap: _noop,
        ),
      ),
      const _Label('Destructive; disabled'),
      const ListRowGroup(children: [
        ListRow(leading: Icon(Icons.logout), title: 'Sign out', destructive: true, onTap: _noop),
        ListRow(leading: Icon(Icons.notifications_outlined), title: 'Notifications', enabled: false, onTap: _noop),
      ]),
      const _Label('Long title, subtitle and value'),
      const AppCard(
        padding: AppCardPadding.none,
        child: ListRow(
          leading: Icon(Icons.location_on_outlined),
          title: 'Hospital Sultanah Bahiyah Specialist Wound Care and Diabetic Foot Clinic',
          subtitle: 'Jalan Langgar, 05460 Alor Setar, Kedah, Malaysia',
          value: '+60 4-740 6233 ext. 1234',
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------------ WoundThumbnail

class _ThumbnailSection extends StatelessWidget {
  const _ThumbnailSection();

  // A public sample photo so the loaded state can be seen in the gallery
  // (needs a network connection); dev-only sample data.
  static const String _sampleUrl = 'https://picsum.photos/id/1025/200';

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> items) => Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: items,
        );
    return _GallerySection('WoundThumbnail', [
      const _Label('md 48 / lg 56 (loaded; needs network)'),
      row(const [
        WoundThumbnail(imageUrl: _sampleUrl, semanticLabel: 'Sample photo'),
        WoundThumbnail(imageUrl: _sampleUrl, semanticLabel: 'Sample photo', size: ThumbSize.lg),
      ]),
      const _Label('No image; error'),
      row(const [
        WoundThumbnail(imageUrl: null, semanticLabel: 'No photo'),
        WoundThumbnail(imageUrl: 'https://invalid.example/none.jpg', semanticLabel: 'Photo failed'),
      ]),
    ]);
  }
}

// --------------------------------------------------------------- MetricValue

class _MetricValueSection extends StatelessWidget {
  const _MetricValueSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('MetricValue', [
      const _Label('Mask area (exact) with change'),
      const MetricValue(
        label: 'Wound area',
        value: 12.4,
        state: MeasurementState.calibrated,
        method: AreaMethod.mask,
        trailing: AreaDeltaChip(delta: -1.2, suffix: 'since 7 Oct 2026'),
      ),
      const _Label('Box area: approx. caption; change approx.'),
      const MetricValue(
        value: 18.4,
        state: MeasurementState.calibrated,
        method: AreaMethod.boundingBox,
        trailing: AreaDeltaChip(delta: -2.1, approximate: true),
      ),
      const _Label('No scale set; not measured; medium; loading'),
      const MetricValue(value: 1240, state: MeasurementState.uncalibrated, method: AreaMethod.boundingBox),
      const MetricValue(value: null, state: MeasurementState.notAvailable, method: AreaMethod.mask),
      const MetricValue(
        value: 6.2,
        state: MeasurementState.calibrated,
        method: AreaMethod.mask,
        size: MetricSize.medium,
      ),
      const MetricValue(value: null, state: MeasurementState.calibrated, method: AreaMethod.mask, loading: true),
    ]);
  }
}

// ------------------------------------------------------------- WoundSizeChart

class _WoundSizeChartSection extends StatelessWidget {
  const _WoundSizeChartSection();

  static List<ChartPoint> _mixed() => [
        ChartPoint(date: DateTime(2026, 9, 16), value: 26, approximate: true),
        ChartPoint(date: DateTime(2026, 9, 23), value: 23.5, approximate: true),
        ChartPoint(date: DateTime(2026, 10, 7), value: 20.5, approximate: true),
        ChartPoint(date: DateTime(2026, 10, 14), value: 14.2, approximate: false),
        ChartPoint(date: DateTime(2026, 11, 2), value: 12.4, approximate: false),
      ];

  @override
  Widget build(BuildContext context) {
    return _GallerySection('WoundSizeChart', [
      const _Label('full: box run dashed, mask run solid, real-date spacing, y from 0'),
      WoundSizeChart(points: _mixed(), state: MeasurementState.calibrated),
      const _Label('full: one point in a box run between mask runs (dot only)'),
      WoundSizeChart(points: [
        ChartPoint(date: DateTime(2026, 10, 1), value: 14, approximate: false),
        ChartPoint(date: DateTime(2026, 10, 8), value: 17, approximate: true),
        ChartPoint(date: DateTime(2026, 10, 20), value: 12, approximate: false),
      ], state: MeasurementState.calibrated),
      const _Label('full: one check; none; px²; loading'),
      WoundSizeChart(
        points: [ChartPoint(date: DateTime(2026, 10, 14), value: 18.4, approximate: true)],
        state: MeasurementState.calibrated,
      ),
      const WoundSizeChart(points: [], state: MeasurementState.calibrated),
      WoundSizeChart(points: [
        ChartPoint(date: DateTime(2026, 10, 1), value: 1240, approximate: true),
        ChartPoint(date: DateTime(2026, 10, 20), value: 980, approximate: true),
      ], state: MeasurementState.uncalibrated),
      const WoundSizeChart(points: [], state: MeasurementState.calibrated, loading: true),
      const _Label('sparkline: latest run only (the two mask checks), first / last values'),
      WoundSizeChart(points: _mixed(), state: MeasurementState.calibrated, variant: ChartVariant.sparkline),
      const _Label('sparkline: all box (approx.)'),
      WoundSizeChart(
        points: _mixed().take(3).toList(),
        state: MeasurementState.calibrated,
        variant: ChartVariant.sparkline,
      ),
    ]);
  }
}

// --------------------------------------------------------------- CheckListRow

class _CheckListRowSection extends StatelessWidget {
  const _CheckListRowSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('CheckListRow', [
      const _Label('Mask with change; first check after a method change; box approx.; baseline'),
      ListRowGroup(children: [
        CheckListRow(
          capturedAt: DateTime(2026, 11, 2, 10, 12),
          area: 12.4,
          measurement: MeasurementState.calibrated,
          approximate: false,
          delta: -1.8,
          review: ReviewStatus.awaitingReview,
          onTap: _noop,
        ),
        CheckListRow(
          capturedAt: DateTime(2026, 10, 14, 9, 45),
          area: 14.2,
          measurement: MeasurementState.calibrated,
          approximate: false,
          onTap: _noop,
        ),
        CheckListRow(
          capturedAt: DateTime(2026, 10, 7, 11, 20),
          area: 20.5,
          measurement: MeasurementState.calibrated,
          approximate: true,
          delta: -3,
          deltaApproximate: true,
          review: ReviewStatus.reviewed,
          onTap: _noop,
        ),
        CheckListRow(
          capturedAt: DateTime(2026, 9, 16, 14, 30),
          area: 26,
          measurement: MeasurementState.calibrated,
          approximate: true,
          isBaseline: true,
          onTap: _noop,
        ),
      ]),
      const _Label('px²; not measured; thumbnail error'),
      ListRowGroup(children: [
        CheckListRow(
          capturedAt: DateTime(2026, 10, 1, 8, 5),
          area: 1240,
          measurement: MeasurementState.uncalibrated,
          approximate: true,
          delta: 85,
          deltaApproximate: true,
          onTap: _noop,
        ),
        CheckListRow(
          thumbnailUrl: 'https://invalid.example/none.jpg',
          capturedAt: DateTime(2026, 9, 28, 16, 40),
          area: null,
          measurement: MeasurementState.notAvailable,
          approximate: true,
          onTap: _noop,
        ),
      ]),
    ]);
  }
}

// ------------------------------------------------------------- DoctorNoteCard

class _DoctorNoteSection extends StatelessWidget {
  const _DoctorNoteSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('DoctorNoteCard (gallery only until doctor review exists)', [
      const _Label('Name and date'),
      DoctorNoteCard(
        noteText: 'Healing well. Keep the dressing dry and continue daily photos.',
        doctorName: 'Lee Wei Ming',
        notedAt: DateTime(2026, 10, 7),
      ),
      const _Label('Date only (no name); no byline'),
      DoctorNoteCard(noteText: 'Please book a review this week.', notedAt: DateTime(2026, 10, 15)),
      const DoctorNoteCard(noteText: 'Continue cleansing with saline.'),
      const _Label('Long note: 6 lines, Show more'),
      DoctorNoteCard(
        noteText: List.filled(
          8,
          'Continue cleansing with saline before applying the new dressing, and keep the area dry.',
        ).join(' '),
        doctorName: 'Saw',
        notedAt: DateTime(2026, 10, 15),
      ),
    ]);
  }
}

// ------------------------------------------------------------ Tissue bar / legend

class _TissueSection extends StatelessWidget {
  const _TissueSection();

  @override
  Widget build(BuildContext context) {
    return _GallerySection('TissueCompositionBar + TissueLegend', [
      const _Label('full: 71.6 / 23.1 / 5.3 → rounds to 72 / 23 / 5 (sums to 100)'),
      const TissueCompositionBar(granulationPercent: 71.6, sloughPercent: 23.1, necroticPercent: 5.3),
      const _Label('full: one tissue only (bestK 1, shown as is)'),
      const TissueCompositionBar(granulationPercent: 100, sloughPercent: 0, necroticPercent: 0),
      const _Label('full: tiny segment (2%) drawn as a sliver; 0% not drawn'),
      const TissueCompositionBar(granulationPercent: 78, sloughPercent: 20, necroticPercent: 2),
      const _Label('full: not available (the common case)'),
      const TissueCompositionBar(
        granulationPercent: 0,
        sloughPercent: 0,
        necroticPercent: 0,
        state: TissueDataState.notAvailable,
      ),
      const _Label('compact: Latest tag; plain row; not available (all three % with names, no headline)'),
      TissueCompositionBar(
        variant: TissueBarVariant.compact,
        dateLabel: '14 Oct',
        tag: const StatusChip(label: 'Latest', icon: Icons.schedule, tone: StatusTone.primary, size: ChipSize.sm),
        granulationPercent: 78,
        sloughPercent: 18,
        necroticPercent: 4,
      ),
      const TissueCompositionBar(
        variant: TissueBarVariant.compact,
        dateLabel: '7 Oct',
        granulationPercent: 70,
        sloughPercent: 22,
        necroticPercent: 8,
      ),
      const TissueCompositionBar(
        variant: TissueBarVariant.compact,
        dateLabel: '30 Sep',
        state: TissueDataState.notAvailable,
        granulationPercent: 0,
        sloughPercent: 0,
        necroticPercent: 0,
      ),
      const _Label('TissueLegend without percentages (tissue map key)'),
      const TissueLegend(showPercentages: false),
      const _Label('LegendItem with description, square swatch'),
      const LegendItem(
        color: AppColors.primary,
        label: 'Earlier check only',
        description: 'Outlined in the earlier photo, not the later one',
        shape: SwatchShape.square,
      ),
    ]);
  }
}

// ------------------------------------------------------- WoundImageFrame / viewer

class _ImageFrameSection extends StatelessWidget {
  const _ImageFrameSection();

  // Public sample photos (need a network connection); dev-only sample data.
  static const String _landscape = 'https://picsum.photos/id/1025/1200/800';
  static const String _portrait = 'https://picsum.photos/id/1062/800/1200';

  @override
  Widget build(BuildContext context) {
    void open(String url) => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const FullScreenImageViewer(
            imageUrl: _portrait,
            heroTag: 'gallery-viewer',
            title: 'Tissue map, 14 Oct 2026',
          ),
        ));
    return _GallerySection('WoundImageFrame + FullScreenImageViewer', [
      const _Label('contain (measurement views): portrait photo letterboxed, corner label'),
      WoundImageFrame(
        imageUrl: _portrait,
        semanticLabel: 'Sample photo',
        cornerLabel: 'A · 16 Sep',
        onTap: () => open(_portrait),
      ),
      const _Label('cover (list cards), 16:10, with caption'),
      const WoundImageFrame(
        imageUrl: _landscape,
        aspectRatio: 16 / 10,
        fit: BoxFit.cover,
        semanticLabel: 'Sample photo',
        caption: Text('Caption under the frame'),
      ),
      const _Label('loading (signed link still being fetched)'),
      const WoundImageFrame(imageUrl: null, isLoading: true, semanticLabel: 'Loading'),
      const _Label('no image; error with Try again'),
      const WoundImageFrame(imageUrl: null, semanticLabel: 'No image'),
      WoundImageFrame(imageUrl: 'https://invalid.example/none.jpg', semanticLabel: 'Broken', onRetry: _noop),
      // Small frames (under 160pt tall): icon-only message, text in semantics.
      const Row(children: [
        SizedBox(width: 140, child: WoundImageFrame(imageUrl: null, aspectRatio: 1, semanticLabel: 'Small, no image')),
        SizedBox(width: AppSpacing.md),
        SizedBox(
          width: 140,
          child: WoundImageFrame(
            imageUrl: 'https://invalid.example/none.jpg',
            aspectRatio: 1,
            semanticLabel: 'Small, broken',
            onRetry: _noop,
          ),
        ),
      ]),
      const _Label('Tap the first frame to open the full-screen viewer'),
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
    ('compareEarlier', AppColors.compareEarlier),
    ('compareLater', AppColors.compareLater),
    ('compareBoth', AppColors.compareBoth),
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

// ---------------------------------------------------------- StepProgressHeader

class _StepProgressHeaderSection extends StatelessWidget {
  const _StepProgressHeaderSection();

  @override
  Widget build(BuildContext context) => const _GallerySection('StepProgressHeader', [
        _Label('First step'),
        StepProgressHeader(step: 1, totalSteps: 4, stepLabel: 'Choose'),
        _Label('Middle step'),
        StepProgressHeader(step: 2, totalSteps: 4, stepLabel: 'Set scale'),
        _Label('Last step'),
        StepProgressHeader(step: 4, totalSteps: 4, stepLabel: 'Analyse'),
        _Label('Long label (wraps)'),
        StepProgressHeader(step: 3, totalSteps: 4, stepLabel: 'Mark the wound and every other region you want measured'),
      ]);
}

// --------------------------------------------------------- ProcessingStepList

class _ProcessingStepListSection extends StatelessWidget {
  const _ProcessingStepListSection();

  @override
  Widget build(BuildContext context) => const _GallerySection('ProcessingStepList', [
        _Label('Done, active, pending'),
        ProcessingStepList(steps: [
          ProcessingStep(label: 'Uploading photo', state: ProcessingStepState.done),
          ProcessingStep(label: 'Outlining the wound', state: ProcessingStepState.active),
          ProcessingStep(label: 'Classifying tissue', state: ProcessingStepState.pending),
        ]),
        _Label('Single active step'),
        ProcessingStepList(steps: [ProcessingStep(label: 'Assessment loaded', state: ProcessingStepState.active)]),
        _Label('Empty (renders nothing)'),
        ProcessingStepList(steps: []),
        _Label('Long label (wraps)'),
        ProcessingStepList(steps: [
          ProcessingStep(
              label: 'Waiting for a recommendation that is already being generated for this assessment…',
              state: ProcessingStepState.active),
        ]),
      ]);
}

// ---------------------------------------------------------------- SelectChip

class _SelectChipSection extends StatefulWidget {
  const _SelectChipSection();

  @override
  State<_SelectChipSection> createState() => _SelectChipSectionState();
}

class _SelectChipSectionState extends State<_SelectChipSection> {
  int _slot = 1;
  int _type = 0;

  static const _slots = ['9:00 AM', '10:00 AM', '11:00 AM', '1:00 PM', '2:00 PM', '3:00 PM'];
  static const _taken = {3};

  @override
  Widget build(BuildContext context) {
    return _GallerySection('SelectChip', [
      const _Label('States: unselected, selected, disabled (taken), with icon, long label'),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          const SelectChip(label: '9:00 AM', onTap: _noop),
          const SelectChip(label: '10:00 AM', selected: true, onTap: _noop),
          const SelectChip(label: '11:00 AM', enabled: false, onTap: _noop),
          const SelectChip(label: 'Left leg', icon: Icons.location_on_outlined, onTap: _noop),
          const SelectChip(label: 'Lower left leg, outer side above the ankle', icon: Icons.location_on_outlined, onTap: _noop),
        ],
      ),
      const _Label('Appointment type (interactive)'),
      Row(
        children: [
          for (final (i, label, icon) in [
            (0, 'In clinic', Icons.location_on_outlined),
            (1, 'Video call', Icons.videocam_outlined),
          ]) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SelectChip(label: label, icon: icon, selected: _type == i, onTap: () => setState(() => _type = i)),
            ),
          ],
        ],
      ),
      const _Label('Time slots, 3 columns (interactive; 1:00 PM taken)'),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 2.2,
        children: [
          for (var i = 0; i < _slots.length; i++)
            SelectChip(
              label: _slots[i],
              selected: _slot == i,
              enabled: !_taken.contains(i),
              onTap: () => setState(() => _slot = i),
            ),
        ],
      ),
    ]);
  }
}

// ---------------------------------------------------------------- StatTile

class _StatTileSection extends StatelessWidget {
  const _StatTileSection();

  @override
  Widget build(BuildContext context) {
    return const _GallerySection('StatTile', [
      _Label('Icon + value + detail (Booked summary)'),
      StatTile(icon: Icons.calendar_today_outlined, value: 'Fri, 23 Oct 2026', detail: '10:30 AM'),
      _Label('With overline label'),
      StatTile(label: 'Latest check', value: '14 Oct 2026'),
      _Label('Value missing: "—"'),
      StatTile(label: 'Wound area', value: null, icon: Icons.straighten),
      _Label('Long text'),
      StatTile(
        icon: Icons.location_on_outlined,
        value: 'Wound Care Clinic, Hospital Sultanah Aminah Johor Bahru',
        detail: 'Outpatient Pavilion, Suite 204, Jalan Persiaran Abu Bakar Sultan',
      ),
      _Label('Trailing slot, tone'),
      StatTile(
        icon: Icons.videocam_outlined,
        tone: IconTileTone.neutral,
        value: 'Video call',
        trailing: Icon(Icons.chevron_right, color: AppColors.textSecondary),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- AppointmentCard

class _AppointmentCardSection extends StatelessWidget {
  const _AppointmentCardSection();

  static final DateTime _start = DateTime(2026, 10, 23, 10, 30);

  static Widget _actions(List<(String, IconData, bool)> items) => Wrap(
    spacing: AppSpacing.xs,
    children: [
      for (final (label, icon, danger) in items)
        AppButton(
          label: label,
          leading: Icon(icon),
          variant: danger ? AppButtonVariant.destructive : AppButtonVariant.text,
          size: AppButtonSize.compact,
          expand: false,
          onPressed: _noop,
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return _GallerySection('AppointmentCard', [
      const _Label('List · booked · in clinic + address · Directions / Call clinic / Cancel'),
      AppointmentCard(
        start: _start,
        status: AppointmentCardStatus.booked,
        type: AppointmentCardType.inClinic,
        clinicName: 'Wound Care Clinic',
        location: 'Outpatient Pavilion, Suite 204',
        actions: _actions([
          ('Directions', Icons.directions_outlined, false),
          ('Call clinic', Icons.call_outlined, false),
          ('Cancel', Icons.close, false),
        ]),
      ),
      const _Label('List · in clinic, no clinic details (no address, no Directions / Call)'),
      AppointmentCard(
        start: _start,
        status: AppointmentCardStatus.booked,
        type: AppointmentCardType.inClinic,
        actions: _actions([('Cancel', Icons.close, false)]),
      ),
      const _Label('List · today · video call · Join call'),
      AppointmentCard(
        start: _start,
        status: AppointmentCardStatus.today,
        type: AppointmentCardType.video,
        clinicName: 'Wound Care Clinic',
        actions: _actions([
          ('Join call', Icons.videocam_outlined, false),
          ('Call clinic', Icons.call_outlined, false),
          ('Cancel', Icons.close, false),
        ]),
      ),
      const _Label('List · video call, no Meet link yet (note, no Join call)'),
      AppointmentCard(
        start: _start,
        status: AppointmentCardStatus.booked,
        type: AppointmentCardType.video,
        clinicName: 'Wound Care Clinic',
        note: 'The link is in your calendar invite.',
        actions: _actions([
          ('Call clinic', Icons.call_outlined, false),
          ('Cancel', Icons.close, false),
        ]),
      ),
      const _Label('List · past / cancelled (Past tab, no actions, never "Completed")'),
      AppointmentCard(
        start: DateTime(2026, 10, 7, 11),
        status: AppointmentCardStatus.past,
        type: AppointmentCardType.inClinic,
        clinicName: 'Wound Care Clinic',
        location: 'Outpatient Pavilion, Suite 204',
      ),
      AppointmentCard(
        start: DateTime(2026, 9, 23, 9, 30),
        status: AppointmentCardStatus.cancelled,
        type: AppointmentCardType.video,
        clinicName: 'Wound Care Clinic',
      ),
      const _Label('List · no clinic name (line hidden)'),
      AppointmentCard(start: _start, status: AppointmentCardStatus.booked, type: AppointmentCardType.inClinic),
      const _Label('List · long clinic name'),
      AppointmentCard(
        start: _start,
        status: AppointmentCardStatus.booked,
        type: AppointmentCardType.inClinic,
        clinicName: 'Wound Care Clinic, Hospital Sultanah Aminah Johor Bahru (Outpatient Pavilion)',
      ),
      const _Label('Highlight (Home) · in clinic · Directions / Call clinic · tap = Appointments'),
      AppointmentCard(
        variant: AppointmentCardVariant.highlight,
        start: _start,
        status: AppointmentCardStatus.booked,
        type: AppointmentCardType.inClinic,
        clinicName: 'Wound Care Clinic',
        location: 'Outpatient Pavilion, Suite 204',
        onTap: _noop,
        actions: _actions([
          ('Directions', Icons.directions_outlined, false),
          ('Call clinic', Icons.call_outlined, false),
        ]),
      ),
      const _Label('Highlight · today · video call · Join call / Call clinic'),
      AppointmentCard(
        variant: AppointmentCardVariant.highlight,
        start: _start,
        status: AppointmentCardStatus.today,
        type: AppointmentCardType.video,
        clinicName: 'Wound Care Clinic',
        onTap: _noop,
        actions: _actions([
          ('Join call', Icons.videocam_outlined, false),
          ('Call clinic', Icons.call_outlined, false),
        ]),
      ),
      const _Label('Highlight · video call, no Meet link (note)'),
      AppointmentCard(
        variant: AppointmentCardVariant.highlight,
        start: _start,
        status: AppointmentCardStatus.booked,
        type: AppointmentCardType.video,
        clinicName: 'Wound Care Clinic',
        note: 'The link is in your calendar invite.',
        onTap: _noop,
      ),
      const _Label('Highlight · video call, no clinic name, no actions'),
      AppointmentCard(
        variant: AppointmentCardVariant.highlight,
        start: _start,
        status: AppointmentCardStatus.today,
        type: AppointmentCardType.video,
      ),
    ]);
  }
}

