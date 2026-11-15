import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/comparison/widgets/comparison_change.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_theme.dart';

import '../../support/fake_wound_repository.dart';

DateTime _d(int day) => DateTime(2026, 10, day);

final _wounds = [
  fakeCheck('leg-2', site: 'Leg', at: _d(9)),
  fakeCheck('head-2', site: 'Head', at: _d(8)),
  fakeCheck('leg-1', site: 'Leg', at: _d(5)),
  fakeCheck('head-1', site: 'Head', at: _d(2)),
  fakeCheck('none-1', at: _d(1)),
];

final _comparisons = [
  fakeComparison('c-leg', 'leg-1', 'leg-2'),
  fakeComparison('c-head', 'head-1', 'head-2'),
];

FakeWoundRepository _repo() => FakeWoundRepository()
  ..emit(_wounds)
  ..emitComparisons(_comparisons);

/// Starts a bloc on [repo] and closes both after the test (repo first).
ComparisonBloc _bloc(FakeWoundRepository repo, ComparisonEvent start) {
  final bloc = ComparisonBloc(woundRepository: repo)..add(start);
  addTearDown(() async {
    await repo.close();
  });
  return bloc;
}

void main() {
  test('no site: the picker offers every check and history has every comparison', () async {
    final bloc = _bloc(_repo(), const ComparisonStarted());
    await pumpEventQueue();
    expect(bloc.state.availableWounds, hasLength(5));
    expect(bloc.state.comparisonsLoaded, isTrue);
    expect(bloc.state.comparisons.map((c) => c.id), ['c-leg', 'c-head']);
  });

  test('a site limits the picker and the history to that site', () async {
    final bloc = _bloc(_repo(), const ComparisonStarted(woundType: 'Head'));
    await pumpEventQueue();
    expect(bloc.state.availableWounds.map((w) => w.originalImageName), ['head-2', 'head-1']);
    expect(bloc.state.comparisons.map((c) => c.id), ['c-head']);
  });

  test('checks without a wound type belong to Default Wound', () async {
    final bloc = _bloc(_repo(), const ComparisonStarted(woundType: 'Default Wound'));
    await pumpEventQueue();
    expect(bloc.state.availableWounds.single.originalImageName, 'none-1');
    expect(bloc.state.comparisons, isEmpty);
  });

  test('the picker only offers checks that have an overlay (unchanged rule)', () async {
    final repo = _repo()..withOverlay = {'leg-2'};
    final bloc = _bloc(repo, const ComparisonStarted(woundType: 'Leg'));
    await pumpEventQueue();
    expect(bloc.state.availableWounds.map((w) => w.originalImageName), ['leg-2']);
  });

  test('new comparisons are filtered by site as they arrive', () async {
    final repo = _repo();
    final bloc = _bloc(repo, const ComparisonStarted(woundType: 'Leg'));
    await pumpEventQueue();
    repo.emitComparisons([fakeComparison('c-leg-2', 'leg-2', 'leg-1'), ..._comparisons]);
    await pumpEventQueue();
    expect(bloc.state.comparisons.map((c) => c.id), ['c-leg-2', 'c-leg']);
  });

  test('ComparisonWoundsRefreshed keeps the site filter', () async {
    final bloc = _bloc(_repo(), const ComparisonStarted(woundType: 'Head'))
      ..add(const ComparisonWoundsRefreshed());
    await pumpEventQueue();
    expect(bloc.state.availableWounds.map((w) => w.originalImageName), ['head-2', 'head-1']);
  });

  testWidgets('ComparePicker shows the A/B slots and the site’s recent results',
      (tester) async {
    final repo = _repo();
    final bloc = _bloc(repo, const ComparisonStarted(woundType: 'Leg'));
    final dashboard = DashboardBloc(woundRepository: repo)..add(const DashboardStarted());
    addTearDown(dashboard.close);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: MultiBlocProvider(
          providers: [BlocProvider.value(value: bloc), BlocProvider.value(value: dashboard)],
          child: const ComparePicker(),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('Choose check A'), findsOneWidget);
    expect(find.text('Choose check B'), findsOneWidget);
    expect(find.text('Past comparisons'), findsOneWidget);
    expect(find.byType(PastComparisonRow), findsOneWidget, reason: 'only the Leg comparison');
    expect(find.textContaining('Size change'), findsNothing, reason: 'the stored pixel ratio is not shown');
    expect(bloc.state.status, isNot(ComparisonStatus.failure));
  });

  test('close() finishes while the wounds stream is still open (no leaked listener)', () async {
    final repo = _repo();
    addTearDown(repo.close);
    final bloc = ComparisonBloc(woundRepository: repo)
      ..add(const ComparisonStarted(woundType: 'Leg'));
    await pumpEventQueue();
    await bloc.close().timeout(const Duration(seconds: 2));
    expect(bloc.isClosed, isTrue);
  });

  group('Past comparisons loading (regression: "No comparisons yet" too early)', () {
    test('comparisons before the site\'s checks: not "loaded" until the checks arrive', () async {
      // Real order: saved comparisons arrive first, checks later.
      final repo = FakeWoundRepository()
        ..emitComparisons([fakeComparison('c-leg', 'leg-1', 'leg-2'), fakeComparison('c-head', 'head-1', 'head-2')]);
      final bloc = ComparisonBloc(woundRepository: repo)..add(const ComparisonStarted(woundType: 'Leg'));
      await pumpEventQueue();
      expect(bloc.state.comparisonsLoaded, isFalse, reason: 'checks unknown: still loading, not empty');

      repo.emit([
        fakeCheck('leg-1', site: 'Leg', at: DateTime(2026, 10, 1)),
        fakeCheck('leg-2', site: 'Leg', at: DateTime(2026, 10, 9)),
        fakeCheck('head-1', site: 'Head', at: DateTime(2026, 10, 2)),
      ]);
      await pumpEventQueue();
      expect(bloc.state.comparisonsLoaded, isTrue);
      expect(bloc.state.comparisons.map((c) => c.id), ['c-leg']);
      await repo.close();
      await bloc.close();
    });

    test('checks fail to load: comparisons show an error, not loading forever', () async {
      final repo = FakeWoundRepository()..emitComparisons([fakeComparison('c-leg', 'leg-1', 'leg-2')]);
      final bloc = ComparisonBloc(woundRepository: repo)..add(const ComparisonStarted(woundType: 'Leg'));
      await pumpEventQueue();
      repo.fail(Exception('offline'));
      await pumpEventQueue();
      expect(bloc.state.comparisonsLoaded, isTrue);
      expect(bloc.state.comparisonsError, isNotNull);
      await repo.close();
      await bloc.close();
    });

    test('Remove on A or B keeps the saved comparisons', () async {
      final repo = _repo();
      final bloc = _bloc(repo, const ComparisonStarted(woundType: 'Leg'));
      await pumpEventQueue();
      expect(bloc.state.comparisons, isNotEmpty);
      final check = bloc.state.availableWounds.first;
      bloc
        ..add(ComparisonWoundASelected(check))
        ..add(const ComparisonWoundADeselected())
        ..add(ComparisonWoundBSelected(check))
        ..add(const ComparisonWoundBDeselected());
      await pumpEventQueue();
      expect(bloc.state.woundA, isNull);
      expect(bloc.state.woundB, isNull);
      expect(bloc.state.comparisonsLoaded, isTrue);
      expect(bloc.state.comparisons.map((c) => c.id), ['c-leg']);
    });
  });

  testWidgets('a saved comparison whose checks aren\'t loaded still shows, without a change', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: PastComparisonRow(
          comparison: fakeComparison('c-gone', 'gone-1', 'gone-2'),
          checksByName: const {},
          onTap: () {},
        ),
      ),
    ));
    expect(find.byType(PastComparisonRow), findsOneWidget);
    expect(find.byType(AreaDeltaChip), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
