import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/comparison/widgets/comparison_change.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// All saved comparisons for the wound, from the nearest [ComparisonBloc]
/// (pushed with `BlocProvider.value`). Each row's change comes from the two
/// checks (`comparisonChange`), never the stored pixel ratio (decision AO).
class ComparisonHistoryScreen extends StatelessWidget {
  const ComparisonHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final checksByName = {
      for (final w in context.watch<DashboardBloc>().state.allWounds) w.originalImageName: w,
    };
    return Scaffold(
      appBar: const AppTopBar.detail(title: 'Past comparisons'),
      body: BlocBuilder<ComparisonBloc, ComparisonState>(
        builder: (context, state) {
          final Widget body;
          if (!state.comparisonsLoaded) {
            body = const AppCard(child: StateView(kind: StateViewKind.loading, title: 'Loading comparisons…'));
          } else if (state.comparisonsError != null) {
            body = const AppCard(child: StateView(kind: StateViewKind.error, title: "Couldn't load comparisons"));
          } else if (state.comparisons.isEmpty) {
            body = const AppCard(child: StateView(kind: StateViewKind.empty, title: 'No comparisons yet'));
          } else {
            body = ListRowGroup(children: [
              for (final c in state.comparisons)
                PastComparisonRow(
                  comparison: c,
                  checksByName: checksByName,
                  onTap: () => openPastComparison(context, c),
                ),
            ]);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.md,
              AppSpacing.pageMargin,
              AppSpacing.xl,
            ),
            children: [body],
          );
        },
      ),
    );
  }
}
