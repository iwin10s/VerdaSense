import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/views/comparison_history_screen.dart';
import 'package:verdasense/screens/comparison/views/comparison_results_screen.dart';
import 'package:verdasense/screens/comparison/widgets/comparison_change.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';
import 'package:wound_repository/wound_repository.dart';

/// The wound detail's Compare tab (decision AO): choose checks A and B,
/// compare them, and the recent comparisons. Uses the nearest
/// [ComparisonBloc] (started with `ComparisonStarted(woundType: site)`);
/// its events and flow are unchanged.
class ComparePicker extends StatelessWidget {
  const ComparePicker({super.key});

  static const String compareLabel = 'Compare checks';
  static const String helperText = 'Choose two checks to see how the outlined area changed.';

  void _openResults(BuildContext context) {
    final bloc = context.read<ComparisonBloc>();
    bloc.add(const ComparisonCompareRequested());
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BlocProvider.value(value: bloc, child: const ComparisonResultsScreen()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final checksByName = {
      for (final w in context.watch<DashboardBloc>().state.allWounds) w.originalImageName: w,
    };
    return BlocBuilder<ComparisonBloc, ComparisonState>(
      builder: (context, state) {
        final bloc = context.read<ComparisonBloc>();
        final a = state.woundA;
        final b = state.woundB;
        final bothChosen = a != null && b != null;
        final differ = bothChosen && _earlierLater(a, b, (e, l) => comparisonChange(e, l)) == null;

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            AppSpacing.md,
            AppSpacing.pageMargin,
            AppSpacing.xl,
          ),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Slot(
                    letter: 'A',
                    check: a,
                    onChoose: () => _chooseCheck(context, (w) => bloc.add(ComparisonWoundASelected(w)), b),
                    onClear: () => bloc.add(const ComparisonWoundADeselected()),
                  ),
                ),
                const SizedBox(width: AppSpacing.smd),
                Expanded(
                  child: _Slot(
                    letter: 'B',
                    check: b,
                    onChoose: () => _chooseCheck(context, (w) => bloc.add(ComparisonWoundBSelected(w)), a),
                    onClear: () => bloc.add(const ComparisonWoundBDeselected()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: compareLabel,
              leading: const Icon(Icons.compare),
              onPressed: bothChosen ? () => _openResults(context) : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (differ)
              const InfoBanner(message: kMeasuredDifferentlyText, tone: InfoBannerTone.neutral)
            else
              const InfoBanner(message: helperText, layout: InfoBannerLayout.caption),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              title: 'Past comparisons',
              actionLabel: state.comparisons.length > 3 ? 'View all' : null,
              onAction: state.comparisons.length > 3
                  ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => BlocProvider.value(value: bloc, child: const ComparisonHistoryScreen()),
                      ))
                  : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (!state.comparisonsLoaded)
              const AppCard(child: StateView(kind: StateViewKind.loading, title: 'Loading comparisons…'))
            else if (state.comparisonsError != null)
              const AppCard(child: StateView(kind: StateViewKind.error, title: "Couldn't load comparisons"))
            else if (state.comparisons.isEmpty)
              const AppCard(child: StateView(kind: StateViewKind.empty, title: 'No comparisons yet'))
            else
              ListRowGroup(children: [
                for (final c in state.comparisons.take(3))
                  PastComparisonRow(
                    comparison: c,
                    checksByName: checksByName,
                    onTap: () => openPastComparison(context, c),
                  ),
              ]),
          ],
        );
      },
    );
  }
}

/// Opens a saved comparison (a fresh ComparisonBloc loads it, as before).
void openPastComparison(BuildContext context, WoundComparisonModel comparison) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => BlocProvider(
      create: (ctx) => ComparisonBloc(woundRepository: ctx.read<WoundRepository>())
        ..add(ComparisonLoadFromHistory(comparison)),
      child: const ComparisonResultsScreen(),
    ),
  ));
}

T _earlierLater<T>(WoundImageModel a, WoundImageModel b, T Function(WoundImageModel earlier, WoundImageModel later) f) {
  final aFirst = a.createdAt != null && b.createdAt != null && a.createdAt!.isBefore(b.createdAt!);
  return aFirst ? f(a, b) : f(b, a);
}

String _areaText(WoundImageModel check) {
  final area = checkArea(check);
  return formatArea(area.value, calibrated: area.calibrated, approximate: area.approximate);
}

/// One A / B slot: empty ("Choose check A") or the chosen check's photo,
/// date and own area, with Change and Remove.
class _Slot extends StatelessWidget {
  const _Slot({required this.letter, required this.check, required this.onChoose, required this.onClear});

  final String letter;
  final WoundImageModel? check;
  final VoidCallback onChoose;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = check;
    if (c == null) {
      return AppCard(
        onTap: onChoose,
        semanticLabel: 'Choose check $letter',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 160),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const IconTile(icon: Icons.add_photo_alternate_outlined),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Choose check $letter',
                  textAlign: TextAlign.center,
                  style: AppTypography.labelMd.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final date = c.createdAt == null ? '' : formatDate(c.createdAt!);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WoundImageFrame(
            imageUrl: c.imageUrl,
            cacheKey: woundImageCacheKey(c),
            fit: BoxFit.cover,
            cornerLabel: letter,
            semanticLabel: 'Check $letter, $date',
            heroTag: woundImageHeroTag(c.originalImageName, WoundImageView.photo),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(date, style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w600)),
          Text(_areaText(c), style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              AppButton(
                label: 'Change',
                variant: AppButtonVariant.text,
                size: AppButtonSize.compact,
                expand: false,
                onPressed: onChoose,
              ),
              AppButton(
                label: 'Remove',
                variant: AppButtonVariant.text,
                size: AppButtonSize.compact,
                expand: false,
                onPressed: onClear,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The check picker sheet (the list still comes from
/// `ComparisonWoundsRefreshed`, unchanged).
void _chooseCheck(BuildContext context, ValueChanged<WoundImageModel> onChosen, WoundImageModel? exclude) {
  final bloc = context.read<ComparisonBloc>();
  bloc.add(const ComparisonWoundsRefreshed());
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (sheetContext, controller) => BlocBuilder<ComparisonBloc, ComparisonState>(
        bloc: bloc,
        builder: (context, state) {
          final checks = state.availableWounds.where((w) => w.originalImageName != exclude?.originalImageName).toList();
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('Choose a check', style: AppTypography.titleMd.copyWith(color: AppColors.textHeading)),
                ),
                const SizedBox(height: AppSpacing.smd),
                Expanded(
                  child: state.availableWounds.isEmpty && state.status == ComparisonStatus.loading
                      ? const StateView(kind: StateViewKind.loading, title: 'Loading checks…')
                      : checks.isEmpty
                          ? const StateView(kind: StateViewKind.empty, title: 'No other checks to compare')
                          : ListView.builder(
                              controller: controller,
                              itemCount: checks.length,
                              itemBuilder: (context, i) {
                                final w = checks[i];
                                return ListRow(
                                  leading: ExcludeSemantics(
                                    child: WoundThumbnail(
                                      imageUrl: w.imageUrl,
                                      cacheKey: woundImageCacheKey(w),
                                      semanticLabel: 'Wound photo',
                                    ),
                                  ),
                                  title: w.createdAt == null ? 'Date not recorded' : formatDate(w.createdAt!),
                                  subtitle: w.createdAt == null ? null : formatTime(w.createdAt!),
                                  value: _areaText(w),
                                  valueSemanticsLabel: spokenArea(_areaText(w)),
                                  onTap: () {
                                    onChosen(w);
                                    Navigator.of(context).pop();
                                  },
                                );
                              },
                            ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
