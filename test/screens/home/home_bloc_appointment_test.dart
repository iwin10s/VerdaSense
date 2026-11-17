import 'dart:async';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_repository/home_repository.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart' show kClinicUtcOffset;
import 'package:verdasense/screens/home/blocs/home_bloc.dart';

import '../../support/fake_wound_repository.dart';

Appointment _appt(String id, DateTime date, String time, {String status = 'confirmed'}) => Appointment(
      id: id,
      userId: 'u',
      date: date,
      time: time,
      patientName: 'P',
      phone: '0',
      status: status,
    );

/// [h]:[mi] clinic time (+08:00) as an exact instant.
DateTime _myt(int y, int m, int d, int h, [int mi = 0]) =>
    DateTime.utc(y, m, d, h, mi).subtract(kClinicUtcOffset);

class _Appointments implements AppointmentRepository {
  final controller = StreamController<List<Appointment>>.broadcast();
  int subscriptions = 0;
  ClinicSettings? clinic;
  bool clinicFails = false;

  @override
  Future<ClinicSettings?> getClinicSettings() async {
    if (clinicFails) throw Exception('offline');
    return clinic;
  }

  @override
  Stream<List<Appointment>> getAppointments() {
    subscriptions++;
    return controller.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final now = _myt(2026, 11, 15, 10);

  group('nextAppointmentOf', () {
    test('earliest confirmed appointment that has not ended', () {
      final next = HomeBloc.nextAppointmentOf([
        _appt('later', DateTime(2026, 11, 20), '09:00:00'),
        _appt('soon', DateTime(2026, 11, 16), '14:00:00'),
        _appt('past', DateTime(2026, 11, 14), '09:00:00'),
      ], now);
      expect(next!.id, 'soon');
    });

    test('earlier today has ended; later today is next', () {
      final next = HomeBloc.nextAppointmentOf([
        _appt('this-morning', DateTime(2026, 11, 15), '09:00:00'),
        _appt('this-afternoon', DateTime(2026, 11, 15), '15:00:00'),
      ], now);
      expect(next!.id, 'this-afternoon', reason: '09:00 ended at 10:00');
    });

    test('in progress stays next until it ends (decision AQ)', () {
      final appts = [
        _appt('ten', DateTime(2026, 11, 15), '10:00:00'),
        _appt('later', DateTime(2026, 11, 16), '09:00:00'),
      ];
      expect(HomeBloc.nextAppointmentOf(appts, _myt(2026, 11, 15, 10, 30))!.id, 'ten');
      expect(HomeBloc.nextAppointmentOf(appts, _myt(2026, 11, 15, 11))!.id, 'later');
    });

    test('cancelled and completed appointments are skipped', () {
      final next = HomeBloc.nextAppointmentOf([
        _appt('cancelled', DateTime(2026, 11, 16), '09:00:00', status: 'cancelled'),
        _appt('completed', DateTime(2026, 11, 17), '09:00:00', status: 'completed'),
        _appt('confirmed', DateTime(2026, 11, 18), '09:00:00'),
      ], now);
      expect(next!.id, 'confirmed');
    });

    test('none upcoming → null', () {
      expect(HomeBloc.nextAppointmentOf(const [], now), isNull);
      expect(
        HomeBloc.nextAppointmentOf([_appt('past', DateTime(2026, 11, 1), '09:00:00')], now),
        isNull,
      );
    });

    test('startOf: clinic time (+08:00); HH:MM, HH:MM:SS, unreadable = midnight', () {
      expect(HomeBloc.startOf(_appt('a', DateTime(2026, 11, 16), '14:30')), _myt(2026, 11, 16, 14, 30));
      expect(HomeBloc.startOf(_appt('b', DateTime(2026, 11, 16), '14:30:00')), _myt(2026, 11, 16, 14, 30));
      expect(HomeBloc.startOf(_appt('c', DateTime(2026, 11, 16), 'soon')), _myt(2026, 11, 16, 0));
    });
  });

  group('HomeBloc', () {
    late FakeWoundRepository wounds;
    late _Appointments appointments;
    late HomeBloc bloc;

    setUp(() {
      wounds = FakeWoundRepository()..emit(const []);
      appointments = _Appointments();
      bloc = HomeBloc(
        homeRepository: SupabaseHomeRepo(woundRepository: wounds),
        appointmentRepository: appointments,
        now: () => now,
      )..add(const HomeStarted());
    });
    tearDown(() async {
      await wounds.close();
      await bloc.close();
    });

    test('exposes the next appointment and updates when the list changes', () async {
      await pumpEventQueue();
      appointments.controller.add([_appt('soon', DateTime(2026, 11, 16), '09:00:00')]);
      await pumpEventQueue();
      expect(bloc.state.nextAppointment!.id, 'soon');

      appointments.controller.add([
        _appt('soon', DateTime(2026, 11, 16), '09:00:00', status: 'cancelled'),
      ]);
      await pumpEventQueue();
      expect(bloc.state.nextAppointment, isNull, reason: 'cleared, not kept from before');
    });

    test('an appointments error only hides the next appointment', () async {
      await pumpEventQueue();
      appointments.controller.add([_appt('soon', DateTime(2026, 11, 16), '09:00:00')]);
      await pumpEventQueue();
      appointments.controller.addError(Exception('offline'));
      await pumpEventQueue();
      expect(bloc.state.nextAppointment, isNull);
      expect(bloc.state.status, isNot(HomeStatus.failure));
    });

    test('loads the clinic details; a failure keeps the last ones', () async {
      appointments.clinic = const ClinicSettings(name: 'Demo Clinic', phone: '+60 3-0000 0000');
      bloc.add(const HomeRefreshRequested());
      await pumpEventQueue();
      expect(bloc.state.clinic?.name, 'Demo Clinic');

      appointments.clinicFails = true;
      bloc.add(const HomeRefreshRequested());
      await pumpEventQueue();
      expect(bloc.state.clinic?.name, 'Demo Clinic');
    });

    test('HomeRefreshRequested re-subscribes to appointments', () async {
      await pumpEventQueue();
      expect(appointments.subscriptions, 1);
      bloc.add(const HomeRefreshRequested());
      await pumpEventQueue();
      expect(appointments.subscriptions, 2);
    });
  });
}
