import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';

DateTime _d(int day) => DateTime(2026, 10, day);

/// The hosted screens show spinners while images load, so pumpAndSettle
/// never settles; pump past the route transition instead.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late FakeWoundRepository repo;
  late AnalysisBloc analysis;
  late DashboardBloc dashboard;

  setUp(() async {
    repo = FakeWoundRepository()
      ..emit([
        fakeCheck('leg-2', site: 'Leg', at: _d(9)),
        fakeCheck('head-1', site: 'Head', at: _d(8)),
        fakeCheck('leg-1', site: 'Leg', at: _d(1)),
      ])
      ..emitComparisons(const []);
    analysis = AnalysisBloc(woundRepository: repo)..add(const AnalysisStarted());
    dashboard = DashboardBloc(woundRepository: repo)..add(const DashboardStarted());
    await pumpEventQueue();
  });

  tearDown(() async {
    await repo.close();
    await analysis.close();
    await dashboard.close();
  });

  Future<void> pumpDetail(WidgetTester tester, {WoundDetailTab tab = WoundDetailTab.latest}) async {
    await tester.pumpWidget(
      RepositoryProvider<WoundRepository>.value(
        value: repo,
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: analysis),
            BlocProvider.value(value: dashboard),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => WoundDetailScreen(woundSite: 'Head', initialTab: tab),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
  }

  testWidgets('limits Analysis and Progress to the site; title and three tabs', (tester) async {
    await pumpDetail(tester);
    expect(find.widgetWithText(AppTopBar, 'Head'), findsOneWidget);
    for (final tab in ['Latest', 'Progress', 'Compare']) {
      expect(find.widgetWithText(Tab, tab), findsOneWidget);
    }
    expect(analysis.state.selectedSite, 'Head');
    expect(analysis.state.latestWound!.originalImageName, 'head-1');
    expect(dashboard.state.selectedWoundType, 'Head');
  });

  testWidgets('opens on the requested tab; Compare hosts the picker', (tester) async {
    await pumpDetail(tester, tab: WoundDetailTab.compare);
    expect(find.byType(ComparePicker), findsOneWidget);
    expect(find.text('Select Image A'), findsOneWidget);
  });

  testWidgets('closing resets the shared AnalysisBloc to every site', (tester) async {
    await pumpDetail(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settle(tester);
    expect(find.byType(WoundDetailScreen), findsNothing);
    expect(analysis.state.selectedSite, isNull);
    expect(analysis.state.latestWound!.originalImageName, 'leg-2');
  });
}
