import 'dart:async';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/appointment/blocs/booking_cubit.dart';

import 'fake_appointment_repository.dart';

void main() {
  late FakeAppointmentRepository repo;
  late BookingCubit cubit;
  final day = DateTime(2026, 11, 20);
  final now = myt(2026, 11, 17, 10);

  setUp(() {
    repo = FakeAppointmentRepository()..slots = {'2026-11-20': ['09:00', '10:00', '14:00']};
    cubit = BookingCubit(appointmentRepository: repo, now: () => now);
  });
  tearDown(() => cubit.close());

  group('booking', () {
    test('starts in clinic, no day, no times', () {
      expect(cubit.state.type, AppointmentType.inClinic);
      expect(cubit.state.date, isNull);
      expect(cubit.state.slotsStatus, SlotsStatus.idle);
      expect(cubit.state.canSubmit, isFalse);
    });

    test('choosing a day loads its free times', () async {
      await cubit.dateSelected(day);
      expect(cubit.state.slotsStatus, SlotsStatus.loaded);
      expect(cubit.state.slots, ['09:00', '10:00', '14:00']);
    });

    test('today: times that have started are hidden', () async {
      final today = BookingCubit(appointmentRepository: repo, now: () => myt(2026, 11, 20, 10, 15));
      addTearDown(today.close);
      await today.dateSelected(day);
      expect(today.state.slots, ['14:00']);
    });

    test('a slower, older slots response is ignored', () async {
      final gate = Completer<List<String>>();
      repo.slotGates['2026-11-19'] = gate;
      final first = cubit.dateSelected(DateTime(2026, 11, 19));
      await cubit.dateSelected(day);
      gate.complete(['16:00']);
      await first;
      expect(cubit.state.date, day);
      expect(cubit.state.slots, ['09:00', '10:00', '14:00']);
    });

    test('a new day clears the chosen time', () async {
      await cubit.dateSelected(day);
      cubit.timeSelected('10:00');
      expect(cubit.state.canSubmit, isTrue);
      await cubit.dateSelected(DateTime(2026, 11, 21));
      expect(cubit.state.time, isNull);
    });

    test('slots failure, then Try again', () async {
      repo.slotsError = Exception('offline');
      await cubit.dateSelected(day);
      expect(cubit.state.slotsStatus, SlotsStatus.failure);
      repo.slotsError = null;
      await cubit.retrySlots();
      expect(cubit.state.slotsStatus, SlotsStatus.loaded);
    });

    test('books with the chosen type', () async {
      cubit.typeSelected(AppointmentType.video);
      await cubit.dateSelected(day);
      cubit.timeSelected('14:00');
      await cubit.submit(patientName: 'Pat', phone: '012');
      expect(cubit.state.submit, BookingSubmit.booked);
      expect(cubit.state.booking!.appointment.type, AppointmentType.video);
      expect(repo.booked.single.type, AppointmentType.video);
      expect(repo.booked.single.time, '14:00');
      expect(repo.booked.single.name, 'Pat');
    });

    test('slot taken: nothing booked, time cleared, times reloaded', () async {
      await cubit.dateSelected(day);
      cubit.timeSelected('14:00');
      repo.bookError = const SlotTakenException();
      repo.slots = {'2026-11-20': ['09:00', '10:00']};
      await cubit.submit(patientName: 'Pat', phone: '012');
      expect(cubit.state.submit, BookingSubmit.failed);
      expect(cubit.state.failure, BookingFailure.slotTaken);
      expect(cubit.state.time, isNull);
      expect(cubit.state.slots, ['09:00', '10:00']);
    });

    test('other failure keeps the choice', () async {
      await cubit.dateSelected(day);
      cubit.timeSelected('14:00');
      repo.bookError = const AppointmentRequestException('boom', status: 500);
      await cubit.submit(patientName: 'Pat', phone: '012');
      expect(cubit.state.failure, BookingFailure.other);
      expect(cubit.state.time, '14:00');
    });
  });

  group('reschedule', () {
    final original = appt('a', DateTime(2026, 11, 20), '10:00:00', type: AppointmentType.video);
    late BookingCubit move;

    setUp(() => move = BookingCubit(appointmentRepository: repo, original: original, now: () => now));
    tearDown(() => move.close());

    test('type is fixed to the original', () {
      expect(move.state.type, AppointmentType.video);
      move.typeSelected(AppointmentType.inClinic);
      expect(move.state.type, AppointmentType.video);
    });

    test('the current time is never offered', () async {
      await move.dateSelected(day);
      expect(move.state.slots, ['09:00', '14:00']);
    });

    test('moves to the new time', () async {
      await move.dateSelected(day);
      move.timeSelected('14:00');
      await move.submit();
      expect(move.state.submit, BookingSubmit.rescheduled);
      expect(repo.rescheduled.single.id, 'a');
      expect(repo.rescheduled.single.time, '14:00');
      expect(repo.booked, isEmpty);
    });

    test('slot taken keeps the original (nothing moved)', () async {
      await move.dateSelected(day);
      move.timeSelected('14:00');
      repo.rescheduleError = const SlotTakenException();
      await move.submit();
      expect(move.state.failure, BookingFailure.slotTaken);
      expect(repo.rescheduled, isEmpty);
      expect(move.state.time, isNull);
    });
  });
}
