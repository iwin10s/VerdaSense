import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/diagnostics/perf_log.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/dashboard/views/dashboard_screen.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// Tabs of the wound detail container.
enum WoundDetailTab { latest, progress, compare }

/// One wound site: Latest / Progress / Compare (Stitch "Analysis Result —
/// Left Leg" header and tabs, decision AO / 7d).
///
/// - Title: the site's display name ("Unnamed wound" for the default site);
///   subtitle "Latest check: [date]" from the site's newest dated check,
///   hidden without one. It follows DashboardBloc, so a new upload updates it.
/// - Tabs: `SegmentedControl.tabs`, no swiping (it would fight pinch-zoom on
///   images and dragging on the chart). Each tab is built the first time
///   it's opened and then kept alive, so switching back keeps its scroll
///   position and doesn't reload.
class WoundDetailScreen extends StatefulWidget {
  const WoundDetailScreen({super.key, required this.woundSite, this.initialTab = WoundDetailTab.latest});

  /// The wound type (or 'Default Wound').
  final String woundSite;
  final WoundDetailTab initialTab;

  static const List<String> tabLabels = ['Latest', 'Progress', 'Compare'];

  /// "Latest check: 14 Oct 2026", or null without a dated check.
  static String? latestCheckLine(Iterable<WoundImageModel> checks) {
    DateTime? newest;
    for (final c in checks) {
      final at = c.createdAt;
      if (at != null && (newest == null || at.isAfter(newest))) newest = at;
    }
    return newest == null ? null : 'Latest check: ${formatDate(newest)}';
  }

  @override
  State<WoundDetailScreen> createState() => _WoundDetailScreenState();
}

class _WoundDetailScreenState extends State<WoundDetailScreen> {
  late WoundDetailTab _tab = widget.initialTab;

  /// Tabs opened so far (built once, then kept).
  late final Set<WoundDetailTab> _opened = {widget.initialTab};

  // AnalysisBloc and DashboardBloc are app-wide; keep them to reset on close.
  late final AnalysisBloc _analysisBloc = context.read<AnalysisBloc>();

  @override
  void initState() {
    super.initState();
    PerfLog.start('Wound detail ${widget.initialTab.name}');
    _analysisBloc.add(AnalysisSiteSelected(widget.woundSite));
    context.read<DashboardBloc>().add(DashboardWoundTypeSelected(widget.woundSite));
  }

  @override
  void dispose() {
    // Back to every site for anything else that reads the shared bloc.
    _analysisBloc.add(const AnalysisSiteSelected(null));
    super.dispose();
  }

  Widget _body(WoundDetailTab tab) => switch (tab) {
    WoundDetailTab.latest => const AnalysisResultsScreen(),
    WoundDetailTab.progress => const DashboardScreen(),
    WoundDetailTab.compare => const ComparePicker(),
  };

  @override
  Widget build(BuildContext context) {
    // Select the line itself (a String compares by value), so other
    // DashboardBloc updates don't rebuild the container.
    final latestLine = context.select<DashboardBloc, String?>(
      (b) => WoundDetailScreen.latestCheckLine(b.state.checksForSite(widget.woundSite)),
    );
    return BlocProvider(
      create: (context) =>
          ComparisonBloc(woundRepository: context.read<WoundRepository>())
            ..add(ComparisonStarted(woundType: widget.woundSite)),
      child: Scaffold(
        appBar: AppTopBar.detail(title: woundSiteLabel(widget.woundSite), subtitle: latestLine),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.pageMargin, AppSpacing.sm, AppSpacing.pageMargin, 0),
              child: SegmentedControl(
                options: [for (final label in WoundDetailScreen.tabLabels) SegmentOption(label: label)],
                selectedIndex: _tab.index,
                onChanged: (i) => setState(() {
                  if (i != _tab.index) PerfLog.start('Wound detail ${WoundDetailTab.values[i].name}');
                  _tab = WoundDetailTab.values[i];
                  _opened.add(_tab);
                }),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _tab.index,
                children: [
                  for (final tab in WoundDetailTab.values)
                    // Unopened tabs are an empty box; a hidden tab is kept
                    // but its tickers and semantics are switched off.
                    _opened.contains(tab)
                        ? TickerMode(
                            enabled: tab == _tab,
                            child: ExcludeSemantics(excluding: tab != _tab, child: _body(tab)),
                          )
                        : const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
