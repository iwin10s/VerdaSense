import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/shared/review_mapping.dart';

import '../../support/fake_wound_repository.dart';

DateTime _d(int day) => DateTime(2026, 11, day);

void main() {
  final checks = [
    fakeCheck('leg-1', id: '1', site: 'Leg', at: _d(1)),
    fakeCheck('leg-2', id: '2', site: 'Leg', at: _d(2)),
    fakeCheck('leg-3', id: '3', site: 'Leg', at: _d(3)),
    fakeCheck('leg-x', id: '9', site: 'Leg'), // undated
    fakeCheck('head-1', id: '4', site: 'Head', at: _d(4)),
  ];

  late FakeWoundRepository repo;
  late DashboardBloc bloc;
  setUp(() {
    repo = FakeWoundRepository()..emit(checks);
    bloc = DashboardBloc(woundRepository: repo)..add(const DashboardStarted());
  });
  tearDown(() async {
    await repo.close();
    await bloc.close();
  });

  test('notes keyed by check id; a check with a note is reviewed', () async {
    repo.emitNotes([fakeNote('2'), fakeNote('4', author: 'Nurul Aina')]);
    await pumpEventQueue();
    final s = bloc.state;
    expect(s.notesByCheckId.keys, unorderedEquals(['2', '4']));
    expect(reviewStatusOf(s.noteFor(checks[1])), ReviewStatus.reviewed);
    expect(reviewerNameOf(s.noteFor(checks[1])), 'Tan Mei Ling');
    expect(reviewStatusOf(s.noteFor(checks[0])), ReviewStatus.awaitingReview);
    expect(s.noteFor(fakeCheck('unsaved', site: 'Leg')), isNull, reason: 'no id');
  });

  test('latestNoteForSite: the newest check that has a note, not the newest note', () async {
    repo.emitNotes([
      fakeNote('1', created: _d(20)), // written last, on the oldest check
      fakeNote('2', created: _d(5)),
    ]);
    await pumpEventQueue();
    expect(bloc.state.latestNoteForSite('Leg')?.woundId, '2');
    expect(bloc.state.latestNoteForSite('Head'), isNull);
  });

  test('latestNoteForSite: undated checks come after dated ones', () async {
    repo.emitNotes([fakeNote('9'), fakeNote('1')]);
    await pumpEventQueue();
    expect(bloc.state.latestNoteForSite('Leg')?.woundId, '1');
  });

  test('edited note: author name and the last-edit date', () async {
    repo.emitNotes([
      fakeNote('3', editedBy: 'd2', editor: 'Nurul Aina', created: _d(3), updated: _d(6)),
    ]);
    await pumpEventQueue();
    final note = bloc.state.noteFor(checks[2])!;
    expect(reviewerNameOf(note), 'Tan Mei Ling');
    expect(noteDateOf(note), _d(6));
  });

  test('a notes failure keeps the wounds and every check awaiting review', () async {
    await pumpEventQueue();
    repo.failNotes(Exception('offline'));
    await pumpEventQueue();
    expect(bloc.state.status, DashboardStatus.success);
    expect(bloc.state.allWounds, hasLength(checks.length));
    expect(bloc.state.notesByCheckId, isEmpty);
  });

  test('wound updates and site changes keep the notes', () async {
    repo.emitNotes([fakeNote('2')]);
    await pumpEventQueue();
    repo.emit([...checks, fakeCheck('leg-4', id: '5', site: 'Leg', at: _d(5))]);
    bloc.add(const DashboardWoundTypeSelected('Head'));
    await pumpEventQueue();
    expect(bloc.state.notesByCheckId.keys, ['2']);
  });

  test('refresh resubscribes; sign-out clears the notes; a new start subscribes again', () async {
    await pumpEventQueue();
    expect(repo.watchDoctorNotesCalls, 1);
    repo.emitNotes([fakeNote('2')]);
    await pumpEventQueue();

    bloc.add(const DashboardRefreshRequested());
    await pumpEventQueue();
    expect(repo.watchDoctorNotesCalls, 2);
    expect(bloc.state.notesByCheckId.keys, ['2']);

    bloc.add(const DashboardCleared());
    await pumpEventQueue();
    expect(bloc.state.notesByCheckId, isEmpty);

    bloc.add(const DashboardStarted());
    await pumpEventQueue();
    expect(repo.watchDoctorNotesCalls, 3);
  });

  test('sign-out during a (re)subscribe: nothing of the old account is left running', () async {
    final own = FakeWoundRepository()
      ..emit(checks)
      ..emitNotes([fakeNote('2')]);
    final fresh = DashboardBloc(woundRepository: own);
    fresh
      ..add(const DashboardStarted())
      ..add(const DashboardCleared());
    await pumpEventQueue();
    // Anything the old account's streams would still deliver:
    own
      ..emit(checks)
      ..emitNotes([fakeNote('3')]);
    await pumpEventQueue();
    expect(fresh.state.notesByCheckId, isEmpty);
    expect(fresh.state.allWounds, isEmpty);
    await own.close();
    await fresh.close();
  });

  test('a repeated start keeps the one notes subscription', () async {
    await pumpEventQueue();
    bloc.add(const DashboardStarted());
    await pumpEventQueue();
    expect(repo.watchDoctorNotesCalls, 1);
  });
}
