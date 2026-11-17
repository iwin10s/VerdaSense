import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';

import '../../support/fake_wound_repository.dart';

DateTime _d(int day) => DateTime(2026, 10, day);

void main() {
  final wounds = [
    for (var day = 1; day <= 7; day++) fakeCheck('leg-$day', site: 'Leg', at: _d(day)),
    fakeCheck('head-1', site: 'Head', at: _d(3)),
    fakeCheck('none-1', at: _d(2)),
  ];

  late DashboardBloc bloc;
  late FakeWoundRepository repo;
  setUp(() {
    repo = FakeWoundRepository()..emit(wounds);
    bloc = DashboardBloc(woundRepository: repo)
      ..add(const DashboardStarted());
  });
  tearDown(() => bloc.close());

  test('recentChecks: the newest kRecentChecksCount of the selected site', () async {
    await pumpEventQueue();
    bloc.add(const DashboardWoundTypeSelected('Leg'));
    await pumpEventQueue();
    expect(kRecentChecksCount, 5);
    expect(bloc.state.recentChecks.map((w) => w.originalImageName),
        ['leg-7', 'leg-6', 'leg-5', 'leg-4', 'leg-3']);
    expect(bloc.state.checksNewestFirst, hasLength(7));
  });

  test('recentChecks with fewer checks than the limit', () async {
    await pumpEventQueue();
    bloc.add(const DashboardWoundTypeSelected('Head'));
    await pumpEventQueue();
    expect(bloc.state.recentChecks.map((w) => w.originalImageName), ['head-1']);
  });

  test('checksForSite: newest first, for any site, independent of the selection', () async {
    await pumpEventQueue();
    bloc.add(const DashboardWoundTypeSelected('Head'));
    await pumpEventQueue();
    expect(bloc.state.checksForSite('Leg').first.originalImageName, 'leg-7');
    expect(bloc.state.checksForSite('Leg'), hasLength(7));
    expect(bloc.state.checksForSite('Default Wound').single.originalImageName, 'none-1');
    expect(bloc.state.checksForSite('Elbow'), isEmpty);
  });

  test('site list uses Default Wound for checks without a type', () async {
    await pumpEventQueue();
    expect(bloc.state.woundTypes, ['Default Wound', 'Head', 'Leg']);
  });

  test('a refresh keeps the selected site (clear + start, i.e. a new sign-in, resets it)', () async {
    await pumpEventQueue();
    bloc.add(const DashboardWoundTypeSelected('Head'));
    await pumpEventQueue();
    bloc.add(const DashboardRefreshRequested());
    await pumpEventQueue();
    expect(bloc.state.selectedWoundType, 'Head');
    expect(bloc.state.filteredWounds.single.originalImageName, 'head-1');

    bloc.add(const DashboardCleared());
    bloc.add(const DashboardStarted());
    await pumpEventQueue();
    expect(bloc.state.selectedWoundType, 'Default Wound', reason: 'first site, as before');
  });

  test('a repeated start while loaded does nothing (decision AS); after a clear it loads again', () async {
    await pumpEventQueue();
    final calls = repo.getWoundsCalls;
    bloc.add(const DashboardStarted());
    await pumpEventQueue();
    expect(repo.getWoundsCalls, calls);
    expect(bloc.state.allWounds, isNotEmpty);

    bloc.add(const DashboardCleared());
    await pumpEventQueue();
    expect(bloc.state.allWounds, isEmpty);
    bloc.add(const DashboardStarted());
    await pumpEventQueue();
    expect(repo.getWoundsCalls, calls + 1);
    expect(bloc.state.allWounds, isNotEmpty);
  });

  test('a refresh keeps the loaded wounds while loading (no flash)', () async {
    await pumpEventQueue();
    expect(bloc.state.allWounds, isNotEmpty);
    final states = <DashboardState>[];
    final sub = bloc.stream.listen(states.add);
    bloc.add(const DashboardRefreshRequested());
    await pumpEventQueue();
    await sub.cancel();
    final loading = states.firstWhere((s) => s.status == DashboardStatus.loading);
    expect(loading.allWounds, hasLength(wounds.length));
    expect(loading.filteredWounds, isNotEmpty);
  });
}
