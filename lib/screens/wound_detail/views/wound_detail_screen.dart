import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/dashboard/views/dashboard_screen.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Tabs of the wound detail container.
enum WoundDetailTab { latest, progress, compare }

/// One wound site: Latest / Progress / Compare (component_inventory.md §8,
/// Batch IA-4).
///
/// INTERIM: hosts the existing Analysis, Dashboard and compare-picker
/// screens unchanged, limited to [woundSite]. The real container (Stitch
/// Analysis Result / Progress / Compare) replaces this file in place in
/// Batches 6–7.
class WoundDetailScreen extends StatefulWidget {
  const WoundDetailScreen({
    super.key,
    required this.woundSite,
    this.initialTab = WoundDetailTab.latest,
  });

  /// The wound type (or 'Default Wound').
  final String woundSite;
  final WoundDetailTab initialTab;

  @override
  State<WoundDetailScreen> createState() => _WoundDetailScreenState();
}

class _WoundDetailScreenState extends State<WoundDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: WoundDetailTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  );

  // AnalysisBloc and DashboardBloc are app-wide; keep them to reset on close.
  late final AnalysisBloc _analysisBloc = context.read<AnalysisBloc>();

  @override
  void initState() {
    super.initState();
    _analysisBloc.add(AnalysisSiteSelected(widget.woundSite));
    context.read<DashboardBloc>().add(DashboardWoundTypeSelected(widget.woundSite));
  }

  @override
  void dispose() {
    // Back to every site for anything else that reads the shared bloc.
    _analysisBloc.add(const AnalysisSiteSelected(null));
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ComparisonBloc(
        woundRepository: context.read<WoundRepository>(),
      )..add(ComparisonStarted(woundType: widget.woundSite)),
      child: Scaffold(
        appBar: AppTopBar.detail(title: widget.woundSite),
        body: Column(
          children: [
            Material(
              color: AppColors.surface,
              child: TabBar(
                controller: _tabs,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                labelStyle: AppTypography.labelMd,
                unselectedLabelStyle: AppTypography.labelMd,
                indicatorColor: AppColors.primary,
                dividerColor: AppColors.border,
                tabs: const [
                  Tab(text: 'Latest'),
                  Tab(text: 'Progress'),
                  Tab(text: 'Compare'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: const [
                  AnalysisResultsScreen(),
                  DashboardScreen(showSiteSelector: false),
                  ComparePicker(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
