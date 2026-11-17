import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';

import '../../support/fake_wound_repository.dart';

DateTime _d(int day) => DateTime(2026, 10, day);

// The repository stream is newest first, as Supabase orders it.
final _wounds = [
  fakeCheck('leg-3', site: 'Leg', at: _d(9), overlayUrl: 'o3'),
  fakeCheck('head-1', site: 'Head', at: _d(8)),
  fakeCheck('leg-2', site: 'Leg', at: _d(5)),
  fakeCheck('none-1', at: _d(4)),
  fakeCheck('leg-1', site: 'Leg', at: _d(1)),
];

Future<AnalysisState> _settle(AnalysisBloc bloc) async {
  await pumpEventQueue();
  return bloc.state;
}

void main() {
  late FakeWoundRepository repo;
  late AnalysisBloc bloc;

  setUp(() {
    repo = FakeWoundRepository()..emit(_wounds);
    bloc = AnalysisBloc(woundRepository: repo)..add(const AnalysisStarted());
  });
  tearDown(() => bloc.close());

  test('default: latest and recent across every site (unchanged behaviour)', () async {
    final state = await _settle(bloc);
    expect(state.status, AnalysisStatus.success);
    expect(state.selectedSite, isNull);
    expect(state.latestWound!.originalImageName, 'leg-3');
    expect(state.recentWounds.map((w) => w.originalImageName), ['leg-3', 'head-1']);
    expect(state.latestOverlayUrl, 'o3');
  });

  test('a selected site limits latest and recent to that site', () async {
    await _settle(bloc);
    bloc.add(const AnalysisSiteSelected('Head'));
    var state = await _settle(bloc);
    expect(state.selectedSite, 'Head');
    expect(state.latestWound!.originalImageName, 'head-1');
    expect(state.recentWounds.map((w) => w.originalImageName), ['head-1']);
    expect(state.latestOverlayUrl, isNull, reason: 'not the other site’s overlay');

    bloc.add(const AnalysisSiteSelected('Leg'));
    state = await _settle(bloc);
    expect(state.recentWounds.map((w) => w.originalImageName), ['leg-3', 'leg-2']);
  });

  test('checks without a wound type belong to Default Wound', () async {
    await _settle(bloc);
    bloc.add(const AnalysisSiteSelected('Default Wound'));
    final state = await _settle(bloc);
    expect(state.latestWound!.originalImageName, 'none-1');
  });

  test('a site with no checks shows none (no leftover from another site)', () async {
    await _settle(bloc);
    bloc.add(const AnalysisSiteSelected('Elbow'));
    final state = await _settle(bloc);
    expect(state.status, AnalysisStatus.success);
    expect(state.latestWound, isNull);
    expect(state.recentWounds, isEmpty);
  });

  test('null brings back every site', () async {
    await _settle(bloc);
    bloc
      ..add(const AnalysisSiteSelected('Head'))
      ..add(const AnalysisSiteSelected(null));
    final state = await _settle(bloc);
    expect(state.selectedSite, isNull);
    expect(state.latestWound!.originalImageName, 'leg-3');
  });

  test('a site chosen before the first load applies when the data arrives', () async {
    final early = AnalysisBloc(woundRepository: FakeWoundRepository())
      ..add(const AnalysisSiteSelected('Head'));
    await pumpEventQueue();
    expect(early.state.selectedSite, 'Head');
    await early.close();
  });

  test('the site survives a refresh and new data', () async {
    await _settle(bloc);
    bloc
      ..add(const AnalysisSiteSelected('Head'))
      ..add(const AnalysisRefreshRequested());
    await _settle(bloc);
    repo.emit([fakeCheck('head-2', site: 'Head', at: _d(10)), ..._wounds]);
    final state = await _settle(bloc);
    expect(state.selectedSite, 'Head');
    expect(state.latestWound!.originalImageName, 'head-2');
  });

  test('AnalysisCleared (sign-out) also clears the site', () async {
    await _settle(bloc);
    bloc
      ..add(const AnalysisSiteSelected('Head'))
      ..add(const AnalysisCleared());
    final state = await _settle(bloc);
    expect(state.selectedSite, isNull);
    expect(state.latestWound, isNull);
  });

  test('a repeated start while loaded does nothing; refresh still reloads; clear + start loads again (decision AS)', () async {
    await _settle(bloc);
    final calls = repo.getWoundsCalls;
    bloc.add(const AnalysisStarted());
    await _settle(bloc);
    expect(repo.getWoundsCalls, calls);

    bloc.add(const AnalysisRefreshRequested());
    final refreshed = await _settle(bloc);
    expect(repo.getWoundsCalls, calls + 1);
    expect(refreshed.latestWound, isNotNull);

    bloc.add(const AnalysisCleared());
    final cleared = await _settle(bloc);
    expect(cleared.latestWound, isNull);
    bloc.add(const AnalysisStarted());
    final again = await _settle(bloc);
    expect(repo.getWoundsCalls, calls + 2);
    expect(again.latestWound, isNotNull);
  });
}
