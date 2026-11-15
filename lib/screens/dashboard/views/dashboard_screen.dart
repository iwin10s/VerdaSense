import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/dashboard/widgets/tissue_view.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/shared/area_mapping.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';
import 'package:wound_repository/wound_repository.dart';

/// The wound detail's Progress tab (component_inventory.md §6 Progress,
/// decision AN): Wound size (trend card, full chart, check history) or Tissue
/// (the existing timeline until Batch 7), on one sliver scroll view.
///
/// The selected wound comes from [DashboardBloc] (set by WoundDetailScreen).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.clock = DateTime.now});

  /// The device clock (dates in the current year omit the year).
  final DateTime Function() clock;

  static const String trendHeading = 'Wound size trend';
  static const String historyHeading = 'Check history';

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _view = 0; // 0 = Wound size, 1 = Tissue

  static bool _isBusy(DashboardState s) => s.status == DashboardStatus.loading;
  static bool _isDone(DashboardState s) =>
      s.status == DashboardStatus.success || s.status == DashboardStatus.failure;

  void _reload() => context.read<DashboardBloc>().add(const DashboardRefreshRequested());

  /// Pull to refresh: the spinner stays until the reload finishes.
  Future<void> _refreshAndWait() {
    final bloc = context.read<DashboardBloc>();
    final done = waitForReload(bloc.stream, isBusy: _isBusy, isDone: _isDone);
    bloc.add(const DashboardRefreshRequested());
    return done;
  }

  /// Opens [check] itself. The route gets the BLoCs explicitly; the list
  /// reloads only if the check view returns true ("changed"), which it never
  /// does yet (decision AN).
  Future<void> _openCheck(WoundImageModel check) async {
    final analysis = context.read<AnalysisBloc>();
    final dashboard = context.read<DashboardBloc>();
    final at = check.createdAt;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MultiBlocProvider(
          providers: [
            BlocProvider<AnalysisBloc>.value(value: analysis),
            BlocProvider<DashboardBloc>.value(value: dashboard),
          ],
          child: Scaffold(
            appBar: AppTopBar.detail(
              title: woundSiteLabel(woundSiteOf(check)),
              subtitle: at == null ? null : formatDateTime(at),
            ),
            body: AnalysisResultsScreen(check: check),
          ),
        ),
      ),
    );
    if (changed == true && mounted) dashboard.add(const DashboardRefreshRequested());
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DashboardBloc, DashboardState>(
      // A failed refresh with checks showing keeps them and says so.
      listenWhen: (prev, curr) =>
          prev.status != DashboardStatus.failure &&
          curr.status == DashboardStatus.failure &&
          curr.filteredWounds.isNotEmpty,
      listener: (context, _) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(kRefreshFailedMessage))),
      builder: (context, state) {
        final wounds = state.filteredWounds;
        final hasData = wounds.isNotEmpty;
        final loading = !hasData &&
            (state.status == DashboardStatus.initial || state.status == DashboardStatus.loading);
        final failed = !hasData && state.status == DashboardStatus.failure;

        final List<Widget> body;
        if (loading) {
          body = [_box(const AppCard(child: StateView(kind: StateViewKind.loading, title: 'Loading checks…')))];
        } else if (failed) {
          body = [
            _box(AppCard(
              child: StateView(
                kind: StateViewKind.error,
                title: "Couldn't load your wounds",
                message: 'Check your connection and try again.',
                actionLabel: 'Try again',
                onAction: _reload,
              ),
            )),
          ];
        } else if (!hasData) {
          body = [_box(const AppCard(child: StateView(kind: StateViewKind.empty, title: 'No checks yet')))];
        } else if (_view == 1) {
          body = [_box(TissueView(wounds: wounds))];
        } else {
          body = _woundSizeSlivers(wounds);
        }

        return RefreshIndicator(
          onRefresh: _refreshAndWait,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageMargin,
                  AppSpacing.md,
                  AppSpacing.pageMargin,
                  0,
                ),
                sliver: SliverList.list(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SegmentedControl(
                        style: SegmentedStyle.pill,
                        options: const [
                          SegmentOption(label: 'Wound size', icon: Icons.straighten),
                          SegmentOption(label: 'Tissue', icon: Icons.layers_outlined),
                        ],
                        selectedIndex: _view,
                        onChanged: (i) => setState(() => _view = i),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
              ...body,
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            ],
          ),
        );
      },
    );
  }

  /// A full-width box child with the page margin.
  static Widget _box(Widget child) => SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
        sliver: SliverToBoxAdapter(child: child),
      );

  List<Widget> _woundSizeSlivers(List<WoundImageModel> wounds) {
    final site = groupWoundSites(wounds).first;
    final area = site.latestArea;
    final since = site.previousComparableCheck?.createdAt;
    final trend = areaTrendFor(site.trend);
    final rows = checkRowsOf(site.checks);

    final delta = site.areaDelta == null
        ? null
        : AreaDeltaChip(
            delta: site.areaDelta,
            unit: area.calibrated ? DeltaUnit.cm2 : DeltaUnit.px2,
            suffix: since == null ? null : 'since ${formatDateCompact(since, now: widget.clock())}',
            approximate: site.deltaApproximate,
          );

    final trendCard = AppCard(
      padding: AppCardPadding.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(
                  DashboardScreen.trendHeading,
                  style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
                ),
              ),
              AreaTrendBadge(trend: trend, size: ChipSize.sm),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          MetricValue(
            value: area.value,
            state: measurementStateOf(area),
            method: areaMethodOf(area),
            trailing: delta,
          ),
        ],
      ),
    );

    return [
      _box(trendCard),
      _box(const SizedBox(height: AppSpacing.md)),
      _box(AppCard(
        padding: AppCardPadding.lg,
        child: WoundSizeChart(points: chartPointsFor(site), state: measurementStateOf(area)),
      )),
      _box(const SizedBox(height: AppSpacing.smd)),
      _box(const InfoBanner(message: kAiMeasuredCaption, layout: InfoBannerLayout.caption)),
      _box(const SizedBox(height: AppSpacing.lg)),
      _box(SectionHeader(
        title: DashboardScreen.historyHeading,
        trailingText: rows.length == 1 ? '1 check' : '${rows.length} checks',
      )),
      _box(const SizedBox(height: AppSpacing.sm)),
      // The history: one card, rows built lazily. Each row has its own
      // transparent Material so its tap ripple shows above the card fill.
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
        sliver: DecoratedSliver(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          sliver: SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final row = rows[i];
              return Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i > 0)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        indent: AppSpacing.md,
                        endIndent: AppSpacing.md,
                        color: AppColors.divider,
                      ),
                    CheckListRow(
                      thumbnailUrl: row.check.imageUrl,
                      cacheKey: woundImageCacheKey(row.check),
                      capturedAt: row.check.createdAt,
                      area: row.area.value,
                      measurement: measurementStateOf(row.area),
                      approximate: row.area.approximate,
                      delta: row.delta,
                      deltaApproximate: row.deltaApproximate,
                      isBaseline: row.isBaseline,
                      // Until doctor review exists (CLAUDE.md).
                      review: ReviewStatus.awaitingReview,
                      onTap: () => _openCheck(row.check),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ];
  }
}
