import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/shared/area_mapping.dart';
import 'package:verdasense/screens/shared/review_mapping.dart';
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

  static const String noTissueTitle = 'No tissue breakdown yet';
  static const String noTissueMessage = 'Newer checks include a tissue breakdown.';

  /// "n earlier checks have no tissue breakdown."
  static String missingTissueText(int n) =>
      n == 1 ? '1 earlier check has no tissue breakdown.' : '$n earlier checks have no tissue breakdown.';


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
          body = _tissueSlivers(wounds);
        } else {
          body = _woundSizeSlivers(wounds, state);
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

  /// Progress — Tissue (decision AO): compact rows for checks with tissue
  /// data, newest first; the newest is tagged "Latest"; tap opens the check.
  List<Widget> _tissueSlivers(List<WoundImageModel> wounds) {
    final newestFirst = checkRowsOf(wounds).map((r) => r.check).toList();
    final withData = newestFirst.where((c) => c.tissueComposition != null).toList();
    final missing = newestFirst.length - withData.length;
    if (withData.isEmpty) {
      return [
        _box(const AppCard(
          child: StateView(kind: StateViewKind.empty, title: DashboardScreen.noTissueTitle, message: DashboardScreen.noTissueMessage, icon: Icons.layers_outlined),
        )),
      ];
    }
    final now = widget.clock();
    return [
      _box(SectionHeader(
        title: 'Tissue over time',
        trailingText: withData.length == 1 ? '1 check' : '${withData.length} checks',
      )),
      _box(const SizedBox(height: AppSpacing.sm)),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
        sliver: DecoratedSliver(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadii.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          sliver: SliverList.builder(
            itemCount: withData.length,
            itemBuilder: (context, i) {
              final check = withData[i];
              final c = check.tissueComposition!;
              final at = check.createdAt;
              return Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i > 0)
                      const Divider(height: 1, thickness: 1, indent: AppSpacing.md, endIndent: AppSpacing.md, color: AppColors.divider),
                    Semantics(
                      button: true,
                      hint: 'Opens this check',
                      child: InkWell(
                        onTap: () => _openCheck(check),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.smd),
                          child: TissueCompositionBar(
                            variant: TissueBarVariant.compact,
                            dateLabel: at == null ? CheckListRow.noDateLabel : formatDateCompact(at, now: now),
                            tag: i == 0
                                ? const StatusChip(label: 'Latest', icon: Icons.schedule, tone: StatusTone.primary, size: ChipSize.sm)
                                : null,
                            granulationPercent: c.granulationPercent,
                            sloughPercent: c.sloughPercent,
                            necroticPercent: c.necroticPercent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      if (missing > 0) ...[
        _box(const SizedBox(height: AppSpacing.smd)),
        _box(InfoBanner(message: DashboardScreen.missingTissueText(missing), layout: InfoBannerLayout.caption)),
      ],
      _box(const SizedBox(height: AppSpacing.smd)),
      _box(const InfoBanner(message: kAiMeasuredCaption, layout: InfoBannerLayout.caption)),
    ];
  }

  List<Widget> _woundSizeSlivers(List<WoundImageModel> wounds, DashboardState state) {
    final site = groupWoundSites(wounds).first;
    // The note on this wound's newest check that has one (owner decision B).
    final note = state.latestNoteForSite(site.site);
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
      // Right after the trend card (Stitch "Left Leg — Progress (Wound
      // Size)"); no card without a note (decision AM).
      if (note != null) ...[
        _box(DoctorNoteCard(
          key: ValueKey('note-${note.id}'),
          noteText: note.body,
          doctorName: reviewerNameOf(note),
          notedAt: noteDateOf(note),
        )),
        _box(const SizedBox(height: AppSpacing.md)),
      ],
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
                      review: reviewStatusOf(state.noteFor(row.check)),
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
