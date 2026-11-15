import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/dashboard/views/dashboard_screen.dart';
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
    expect(find.byType(TabBar), findsNothing);
    final tabs = tester.widget<SegmentedControl>(find.byType(SegmentedControl).first);
    expect(tabs.style, SegmentedStyle.tabs);
    expect(tabs.options.map((o) => o.label), ['Latest', 'Progress', 'Compare']);
    expect(analysis.state.selectedSite, 'Head');
    expect(analysis.state.latestWound!.originalImageName, 'head-1');
    expect(dashboard.state.selectedWoundType, 'Head');
  });

  testWidgets('opens on the requested tab; Compare hosts the picker', (tester) async {
    await pumpDetail(tester, tab: WoundDetailTab.compare);
    expect(find.byType(ComparePicker), findsOneWidget);
    expect(find.text('Choose check A'), findsOneWidget);
  });

  testWidgets('closing resets the shared AnalysisBloc to every site', (tester) async {
    await pumpDetail(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settle(tester);
    expect(find.byType(WoundDetailScreen), findsNothing);
    expect(analysis.state.selectedSite, isNull);
    expect(analysis.state.latestWound!.originalImageName, 'leg-2');
  });

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(find.descendant(of: find.byType(SegmentedControl).first, matching: find.text(label)));
    await _settle(tester);
  }

  testWidgets('subtitle: "Latest check: <date>" from the site\'s newest dated check', (tester) async {
    await pumpDetail(tester);
    expect(find.widgetWithText(AppTopBar, 'Latest check: 8\u00A0Oct\u00A02026'), findsOneWidget);
  });

  testWidgets('subtitle updates when a new upload lands for the site', (tester) async {
    await pumpDetail(tester);
    repo.emit([
      fakeCheck('head-2', site: 'Head', at: _d(20)),
      fakeCheck('leg-2', site: 'Leg', at: _d(9)),
      fakeCheck('head-1', site: 'Head', at: _d(8)),
      fakeCheck('leg-1', site: 'Leg', at: _d(1)),
    ]);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await _settle(tester);
    expect(find.widgetWithText(AppTopBar, 'Latest check: 20\u00A0Oct\u00A02026'), findsOneWidget);
  });

  test('subtitle hidden without a dated check', () {
    expect(WoundDetailScreen.latestCheckLine([fakeCheck('x', site: 'Head')]), isNull);
    expect(WoundDetailScreen.latestCheckLine(const []), isNull);
  });

  testWidgets('title uses the display name: "Unnamed wound" for the default site', (tester) async {
    await tester.pumpWidget(
      RepositoryProvider<WoundRepository>.value(
        value: repo,
        child: MultiBlocProvider(
          providers: [BlocProvider.value(value: analysis), BlocProvider.value(value: dashboard)],
          child: MaterialApp(theme: AppTheme.light(), home: const WoundDetailScreen(woundSite: kDefaultWoundSite)),
        ),
      ),
    );
    await _settle(tester);
    expect(find.widgetWithText(AppTopBar, kUnnamedWoundLabel), findsOneWidget);
    expect(find.text(kDefaultWoundSite), findsNothing);
  });

  testWidgets('tabs are built only when first opened, then kept (no reload)', (tester) async {
    await pumpDetail(tester);
    expect(find.byType(DashboardScreen, skipOffstage: false), findsNothing, reason: 'Progress not opened yet');
    expect(find.byType(ComparePicker, skipOffstage: false), findsNothing);

    await tapTab(tester, 'Progress');
    expect(find.byType(DashboardScreen), findsOneWidget);
    final progressState = tester.state(find.byType(DashboardScreen));

    await tapTab(tester, 'Compare');
    expect(find.byType(ComparePicker), findsOneWidget);
    expect(find.byType(DashboardScreen, skipOffstage: false), findsOneWidget, reason: 'kept alive');

    await tapTab(tester, 'Progress');
    expect(tester.state(find.byType(DashboardScreen)), same(progressState), reason: 'same State: not rebuilt');
  });

  testWidgets('no swiping between tabs', (tester) async {
    await pumpDetail(tester);
    await tester.fling(find.byType(AnalysisResultsScreen), const Offset(-300, 0), 1000);
    await _settle(tester);
    final tabs = tester.widget<SegmentedControl>(find.byType(SegmentedControl).first);
    expect(tabs.selectedIndex, WoundDetailTab.latest.index);
    expect(find.byType(DashboardScreen, skipOffstage: false), findsNothing);
  });
}
