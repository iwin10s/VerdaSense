import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/scale_check.dart';
import 'package:verdasense/screens/upload/views/upload_main_screen.dart';
import 'package:verdasense/screens/upload/widgets/upload_close_button.dart';

/// Route name of the upload flow's first step, so the close button can pop
/// back to just before it (component_inventory.md §8, Batch IA-5).
const String kUploadFlowRoute = 'upload-flow';

/// Pushes "New wound check" (Step 1) over the current tab. The flow owns its
/// UploadBloc. On success it lands on the wound detail container for the
/// saved site; cancelling returns to the tab it was opened from (the shell
/// never switches tabs for it).
Future<void> openUploadFlow(BuildContext context) {
  final woundRepository = context.read<WoundRepository>();
  // The most recent existing check of a site, for the scale check (decision
  // AU). App-wide DashboardBloc holds every check; without it, no check.
  DashboardBloc? dashboard;
  try {
    dashboard = context.read<DashboardBloc>();
  } on ProviderNotFoundException {
    dashboard = null;
  }
  ScaleSample? previousCheckOf(String site) {
    final checks = dashboard?.state.checksForSite(site) ?? const [];
    if (checks.isEmpty) return null;
    final newest = checks.first;
    return ScaleSample(pixelsPerCm: newest.pixelsPerCm, maskPixels: newest.tissueComposition?.totalPixels);
  }

  // Unified CV API when configured (VERDASENSE_CV_API_BASE_URL); otherwise
  // the legacy Space flow.
  CvAnalysisClient? cvClient;
  try {
    cvClient = context.read<CvAnalysisClient>();
  } on ProviderNotFoundException {
    cvClient = null;
  }

  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: kUploadFlowRoute),
      builder: (_) => BlocProvider(
        create: (_) => UploadBloc(woundRepository: woundRepository, previousCheckOf: previousCheckOf, cvClient: cvClient)
          ..add(const UploadCategoriesFetchRequested()),
        child: const _UploadFlowPage(),
      ),
    ),
  );
}

class _UploadFlowPage extends StatelessWidget {
  const _UploadFlowPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppTopBar.detail(
        title: 'New wound check',
        actions: [UploadCloseButton()],
      ),
      body: UploadMainScreen(),
    );
  }
}
