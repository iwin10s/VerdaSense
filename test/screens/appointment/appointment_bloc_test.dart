import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_bloc.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_event.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_state.dart';

import 'fake_appointment_repository.dart';

void main() {
  late FakeAppointmentRepository repo;
  late AppointmentBloc bloc;

  setUp(() {
    repo = FakeAppointmentRepository()
      ..current = [appt('a', DateTime(2099, 1, 8), '10:00:00')]
      ..clinic = const ClinicSettings(name: 'Demo Clinic', phone: '+60 3-0000 0000');
    bloc = AppointmentBloc(appointmentRepository: repo);
  });
  tearDown(() => bloc.close());

  test('fetch loads the list and the clinic details', () async {
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    expect(bloc.state.status, AppointmentStatus.success);
    expect(bloc.state.appointments.map((a) => a.id), ['a']);
    expect(bloc.state.clinic?.name, 'Demo Clinic');
  });

  test('a second fetch re-subscribes and keeps the list on screen (no loading state)', () async {
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    final statuses = <AppointmentStatus>[];
    final sub = bloc.stream.listen((s) => statuses.add(s.status));
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    await sub.cancel();
    expect(repo.subscriptions, 2);
    expect(statuses, isNot(contains(AppointmentStatus.loading)));
  });

  test('cancel: marked cancelled at once, then reloaded from the server', () async {
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    final states = <AppointmentState>[];
    final sub = bloc.stream.listen(states.add);
    bloc.add(const AppointmentCancelRequested(appointmentId: 'a'));
    await pumpEventQueue();
    await sub.cancel();

    expect(repo.cancelled, ['a']);
    final success = states.firstWhere((s) => s.status == AppointmentStatus.cancelSuccess);
    expect(success.appointments.single.status, 'cancelled');
    expect(repo.subscriptions, 2, reason: 'reload after a successful cancel (realtime is off)');
    expect(bloc.state.appointments.single.status, 'cancelled');
  });

  test('cancel failure: failure = cancel, the list stays, no reload', () async {
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    repo.cancelError = const AppointmentRequestException('boom', status: 500);
    bloc.add(const AppointmentCancelRequested(appointmentId: 'a'));
    await pumpEventQueue();
    expect(bloc.state.status, AppointmentStatus.error);
    expect(bloc.state.failure, AppointmentFailure.cancel);
    expect(bloc.state.appointments.single.status, 'confirmed');
    expect(repo.subscriptions, 1);
  });

  test('load failure: failure = load (clinic still loads)', () async {
    repo.loadError = Exception('offline');
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    expect(bloc.state.status, AppointmentStatus.error);
    expect(bloc.state.failure, AppointmentFailure.load);
  });

  test('book failure: failure = book', () async {
    repo.bookError = const SlotTakenException();
    bloc.add(AppointmentBookRequested(date: DateTime(2099, 1, 8), time: '10:00', patientName: 'P', phone: '0'));
    await pumpEventQueue();
    expect(bloc.state.failure, AppointmentFailure.book);
  });

  test('upcoming / past split uses the end of the slot', () async {
    repo.current = [appt('ten', DateTime(2026, 11, 20), '10:00:00')];
    bloc.add(const AppointmentFetchRequested());
    await pumpEventQueue();
    expect(bloc.state.upcoming(myt(2026, 11, 20, 10, 30)).length, 1);
    expect(bloc.state.past(myt(2026, 11, 20, 11)).length, 1);
  });
}
