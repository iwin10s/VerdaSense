import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/wounds/blocs/past_records_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';

WoundImageModel _check(String name, {String? site, DateTime? at}) => WoundImageModel(
      userId: 'u1',
      imageUrl: '',
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: 10, height: 10)],
      createdAt: at,
      woundType: site,
    );

void main() {
  late FakeWoundRepository wounds;
  late PastRecordsBloc bloc;

  setUp(() {
    wounds = FakeWoundRepository();
    bloc = PastRecordsBloc(woundRepository: wounds);
  });

  tearDown(() async {
    await wounds.close();
    await bloc.close();
  });

  Future<void> flush() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('loads, groups by site, and never looks up tissue URLs', () async {
    wounds.emit([
      _check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 7)),
      _check('b.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14)),
      _check('c.jpg', site: 'Head', at: DateTime.utc(2026, 9, 3)),
    ]);
    bloc.add(const PastRecordsStarted());
    await flush();
    expect(bloc.state.status, PastRecordsStatus.success);
    expect(bloc.state.sites.map((s) => s.site), ['Left leg', 'Head']);
    expect(wounds.getTissueUrlCalls, 0);
  });

  test('a stream error becomes failure via an event (no late emit) and keeps the list',
      () async {
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 7))]);
    bloc.add(const PastRecordsStarted());
    await flush();
    wounds.fail(Exception('socket closed'));
    await flush();
    expect(bloc.state.status, PastRecordsStatus.failure);
    expect(bloc.state.sites, hasLength(1), reason: 'loaded list kept');
  });

  test('PastRecordsStarted again re-subscribes and keeps the list while loading', () async {
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 7))]);
    bloc.add(const PastRecordsStarted());
    await flush();
    final before = wounds.getWoundsCalls;

    final states = <PastRecordsState>[];
    final sub = bloc.stream.listen(states.add);
    bloc.add(const PastRecordsStarted());
    await flush();
    await sub.cancel();

    expect(wounds.getWoundsCalls, before + 1);
    final loading = states.firstWhere((s) => s.status == PastRecordsStatus.loading);
    expect(loading.sites, hasLength(1), reason: 'no empty list while reloading');
    expect(bloc.state.status, PastRecordsStatus.success);
  });
}
