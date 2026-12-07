import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/widgets/time_assessment_card.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/shared/area_mapping.dart';
import 'package:verdasense/screens/shared/optional_provider.dart';
import 'package:verdasense/screens/shared/review_mapping.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:wound_repository/wound_repository.dart';

/// The Latest tab, or one specific check (decision AN / AO).
///
/// - Latest: the AnalysisBloc's latest check for the selected wound, with
///   pull to refresh.
/// - [check] (opened from Progress): that check, no pull to refresh.
///
/// Either way every value on screen comes from the one check shown, never
/// from another check. The check is looked up again in DashboardBloc by its
/// stored file name, so "Try again" after a reload uses fresh signed links.
class AnalysisResultsScreen extends StatelessWidget {
  const AnalysisResultsScreen({super.key, this.check, this.clock = DateTime.now});

  /// The check to show; null shows the latest check (the Latest tab).
  final WoundImageModel? check;

  /// Dates in the current year omit the year.
  final DateTime Function() clock;

  static bool _isBusy(AnalysisState s) => s.status == AnalysisStatus.loading;
  static bool _isDone(AnalysisState s) =>
      s.status == AnalysisStatus.success || s.status == AnalysisStatus.failure;

  /// Reloads both lists (fresh signed links); used by "Try again".
  static void reload(BuildContext context) {
    context.read<AnalysisBloc>().add(const AnalysisRefreshRequested());
    context.read<DashboardBloc>().add(const DashboardRefreshRequested());
  }

  @override
  Widget build(BuildContext context) {
    final check = this.check;
    if (check != null) {
      return _CheckView(check: check, now: clock());
    }

    return BlocBuilder<AnalysisBloc, AnalysisState>(
      builder: (context, state) {
        final latest = state.latestWound;

        Future<void> refresh() {
          final bloc = context.read<AnalysisBloc>();
          final done = waitForReload(bloc.stream, isBusy: _isBusy, isDone: _isDone);
          reload(context);
          return done;
        }

        final Widget body;
        if (latest != null) {
          body = _CheckView(check: latest, now: clock());
        } else if (state.status == AnalysisStatus.failure) {
          body = AppCard(
            child: StateView(
              kind: StateViewKind.error,
              title: "Couldn't load this check",
              message: 'Check your connection and try again.',
              actionLabel: 'Try again',
              onAction: () => reload(context),
            ),
          );
        } else if (state.status == AnalysisStatus.success) {
          body = const AppCard(child: StateView(kind: StateViewKind.empty, title: 'No checks yet'));
        } else {
          body = const AppCard(child: StateView(kind: StateViewKind.loading, title: 'Loading the latest check…'));
        }

        return RefreshIndicator(
          onRefresh: refresh,
          child: latest != null
              ? body
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  children: [body],
                ),
        );
      },
    );
  }
}

/// One check's view: area and change, review status, the image frame with
/// Photo / Outline / Tissue map, the tissue breakdown, and the AI caption.
class _CheckView extends StatefulWidget {
  const _CheckView({required this.check, required this.now});

  final WoundImageModel check;
  final DateTime now;

  @override
  State<_CheckView> createState() => _CheckViewState();
}

class _CheckViewState extends State<_CheckView> {
  WoundImageView? _view;

  static String? _url(String? url) => (url == null || url.isEmpty) ? null : url;

  @override
  Widget build(BuildContext context) {
    // The same check's latest copy (fresh signed links after a reload).
    final dashboard = context.watch<DashboardBloc>().state;
    final check = dashboard.allWounds.firstWhere(
      (w) => w.originalImageName == widget.check.originalImageName,
      orElse: () => widget.check,
    );
    final at = check.createdAt;
    final note = dashboard.noteFor(check);

    // Change since the previous check measured the same way (shared rule).
    final rows = checkRowsOf(dashboard.checksForSite(woundSiteOf(check)));
    final row = rows.where((r) => r.check.originalImageName == check.originalImageName).firstOrNull;
    final since = row?.previous?.createdAt;
    final delta = row?.delta == null
        ? null
        : AreaDeltaChip(
            delta: row!.delta,
            unit: checkArea(check).calibrated ? DeltaUnit.cm2 : DeltaUnit.px2,
            suffix: since == null ? null : 'since ${formatDateCompact(since, now: widget.now)}',
            approximate: row.deltaApproximate,
          );

    // Outline and tissue map are signed for the check shown, once (the list
    // only signs photos). Until then the frame shows its loading look, so
    // the default view doesn't jump from Photo to Outline.
    final layers = dashboard.checkLayers[check.originalImageName];
    if (layers == null) {
      final bloc = context.read<DashboardBloc>();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) bloc.add(DashboardCheckLayersRequested(check));
      });
    }
    final layersLoading = layers == null || layers.loading;

    // Which images exist, and which view is shown.
    final urls = {
      WoundImageView.photo: _url(check.imageUrl),
      WoundImageView.outline: _url(layers?.outlineUrl),
      WoundImageView.tissueMap: _url(layers?.tissueMapUrl),
    };
    final keys = {
      WoundImageView.photo: woundImageCacheKey(check),
      WoundImageView.outline: woundOverlayCacheKey(check),
      WoundImageView.tissueMap: woundTissueMapCacheKey(check),
    };
    const views = [WoundImageView.photo, WoundImageView.outline, WoundImageView.tissueMap];
    const names = {
      WoundImageView.photo: 'Photo',
      WoundImageView.outline: 'Outline',
      WoundImageView.tissueMap: 'Tissue map',
    };
    var view = _view ?? (urls[WoundImageView.outline] != null ? WoundImageView.outline : WoundImageView.photo);
    if (urls[view] == null && urls[WoundImageView.photo] != null) view = WoundImageView.photo;

    final dateText = at == null ? null : formatDate(at);
    final title = [names[view]!, ?dateText].join(', ');

    void openViewer() {
      final url = urls[view];
      if (url == null) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => FullScreenImageViewer(
          imageUrl: url,
          cacheKey: keys[view],
          heroTag: woundImageHeroTag(check.originalImageName, view),
          title: title,
        ),
      ));
    }

    final composition = check.tissueComposition;
    final children = <Widget>[
      metricValueFor(check, trailing: delta),
      const SizedBox(height: AppSpacing.sm),
      // Reviewed once a doctor has written a note on this check (Stage 8).
      Align(
        alignment: Alignment.centerLeft,
        child: ReviewChip(status: reviewStatusOf(note), doctorName: reviewerNameOf(note)),
      ),
      const SizedBox(height: AppSpacing.md),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedControl(
                style: SegmentedStyle.pill,
                options: [
                  for (final v in views)
                    SegmentOption(
                      label: names[v]!,
                      icon: switch (v) {
                        WoundImageView.photo => Icons.photo_outlined,
                        WoundImageView.outline => Icons.crop_free,
                        _ => Icons.layers_outlined,
                      },
                      enabled: urls[v] != null,
                    ),
                ],
                selectedIndex: views.indexOf(view),
                onChanged: (i) => setState(() => _view = views[i]),
              ),
            ),
            const SizedBox(height: AppSpacing.smd),
            WoundImageFrame(
              key: ValueKey('frame-${view.name}'),
              isLoading: layersLoading,
              imageUrl: urls[view],
              cacheKey: keys[view],
              semanticLabel: title,
              heroTag: woundImageHeroTag(check.originalImageName, view),
              onTap: openViewer,
              onRetry: () => AnalysisResultsScreen.reload(context),
            ),
            if (view == WoundImageView.tissueMap) ...[
              const SizedBox(height: AppSpacing.md),
              if (composition != null)
                TissueCompositionBar(
                  granulationPercent: composition.granulationPercent,
                  sloughPercent: composition.sloughPercent,
                  necroticPercent: composition.necroticPercent,
                )
              else ...[
                // The map's key, without percentages, then a neutral note.
                const TissueLegend(showPercentages: false),
                const SizedBox(height: AppSpacing.smd),
                const TissueCompositionBar(
                  granulationPercent: 0,
                  sloughPercent: 0,
                  necroticPercent: 0,
                  state: TissueDataState.notAvailable,
                ),
              ],
            ],
          ],
        ),
      ),
      // Only with the unified CV API configured; the card hides itself for
      // checks saved without an assessment.
      if (check.id != null && readOptional<CvAnalysisClient>(context) != null)
        TimeAssessmentCard(key: ValueKey('time-${check.id}'), woundId: check.id!),
      // The doctor's note on this check, just above the AI caption (Stitch
      // "Analysis Result — Left Leg"). No card without a note (decision AM).
      if (note != null) ...[
        const SizedBox(height: AppSpacing.md),
        DoctorNoteCard(
          key: ValueKey('note-${note.id}'),
          noteText: note.body,
          doctorName: reviewerNameOf(note),
          notedAt: noteDateOf(note),
        ),
      ],
      const SizedBox(height: AppSpacing.smd),
      const InfoBanner(message: kAiMeasuredCaption, layout: InfoBannerLayout.caption),
    ];

    final padding = const EdgeInsets.fromLTRB(
      AppSpacing.pageMargin,
      AppSpacing.md,
      AppSpacing.pageMargin,
      AppSpacing.xl,
    );
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: padding,
      children: children,
    );
  }
}
