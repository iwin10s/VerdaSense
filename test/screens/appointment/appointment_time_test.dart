import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';

/// [h]:[mi] clinic time (+08:00) as an exact instant, independent of the
/// machine running the tests.
DateTime myt(int y, int m, int d, int h, [int mi = 0]) => DateTime.utc(y, m, d, h, mi).subtract(kClinicUtcOffset);

Appointment appt(
  String id,
  DateTime date,
  String time, {
  String status = 'confirmed',
  AppointmentType type = AppointmentType.inClinic,
}) =>
    Appointment(
      id: id,
      userId: 'u',
      date: date,
      time: time,
      patientName: 'P',
      phone: '0',
      status: status,
      type: type,
    );

void main() {
  group('appointmentStart / End', () {
    test('date + time are clinic time (+08:00), as an exact instant', () {
      final a = appt('a', DateTime(2026, 11, 20), '10:00:00');
      expect(appointmentStart(a), DateTime.utc(2026, 11, 20, 2));
      expect(appointmentStart(a).isUtc, isTrue);
      expect(appointmentEnd(a), DateTime.utc(2026, 11, 20, 3), reason: 'one slot = 1 hour');
    });

    test('HH:MM and HH:MM:SS both work; an unreadable time counts as midnight clinic time', () {
      expect(appointmentStart(appt('a', DateTime(2026, 11, 16), '14:30')), myt(2026, 11, 16, 14, 30));
      expect(appointmentStart(appt('b', DateTime(2026, 11, 16), '14:30:00')), myt(2026, 11, 16, 14, 30));
      expect(appointmentStart(appt('c', DateTime(2026, 11, 16), 'soon')), myt(2026, 11, 16, 0));
    });

    test('a clinic-time 00:30 is the previous day in UTC', () {
      expect(appointmentStart(appt('a', DateTime(2026, 11, 16), '00:30')), DateTime.utc(2026, 11, 15, 16, 30));
    });
  });

  group('Upcoming / Past boundary is the END (decision AQ)', () {
    final a = appt('a', DateTime(2026, 11, 20), '10:00:00');

    test('10:00 appointment at 10:30: upcoming, Today', () {
      final now = myt(2026, 11, 20, 10, 30);
      expect(hasEnded(a, now), isFalse);
      expect(isUpcoming(a, now), isTrue);
      expect(upcomingOf([a], now), [a]);
      expect(pastOf([a], now), isEmpty);
      expect(cardStatusOf(a, now), AppointmentCardStatus.today);
    });

    test('10:00 appointment at 11:00: past', () {
      final now = myt(2026, 11, 20, 11);
      expect(hasEnded(a, now), isTrue);
      expect(isUpcoming(a, now), isFalse);
      expect(upcomingOf([a], now), isEmpty);
      expect(pastOf([a], now), [a]);
      expect(cardStatusOf(a, now), AppointmentCardStatus.past);
    });

    test('one microsecond before the end: still upcoming', () {
      final now = myt(2026, 11, 20, 11).subtract(const Duration(microseconds: 1));
      expect(isUpcoming(a, now), isTrue);
    });

    test('the same instant from a phone in another time zone gives the same answer', () {
      final now = myt(2026, 11, 20, 10, 30);
      expect(isUpcoming(a, now.toLocal()), isUpcoming(a, now.toUtc()));
    });
  });

  group('cardStatusOf', () {
    final now = myt(2026, 11, 20, 9);

    test('booked on a later day, today on the same clinic day', () {
      expect(cardStatusOf(appt('a', DateTime(2026, 11, 21), '09:00'), now), AppointmentCardStatus.booked);
      expect(cardStatusOf(appt('b', DateTime(2026, 11, 20), '15:00'), now), AppointmentCardStatus.today);
    });

    test('"today" follows the clinic day, not UTC', () {
      // 23:30 UTC on the 19th is already 07:30 on the 20th in Malaysia.
      final lateUtc = DateTime.utc(2026, 11, 19, 23, 30);
      expect(cardStatusOf(appt('a', DateTime(2026, 11, 20), '15:00'), lateUtc), AppointmentCardStatus.today);
    });

    test('cancelled stays cancelled, past or future', () {
      expect(cardStatusOf(appt('a', DateTime(2026, 11, 25), '09:00', status: 'cancelled'), now),
          AppointmentCardStatus.cancelled);
      expect(cardStatusOf(appt('b', DateTime(2026, 11, 1), '09:00', status: 'cancelled'), now),
          AppointmentCardStatus.cancelled);
    });

    test('"completed" in the database shows as Past, never Completed', () {
      expect(cardStatusOf(appt('a', DateTime(2026, 11, 25), '09:00', status: 'completed'), now),
          AppointmentCardStatus.past);
    });
  });

  group('lists', () {
    final now = myt(2026, 11, 20, 11, 30);
    final later = appt('later', DateTime(2026, 11, 22), '09:00');
    final soon = appt('soon', DateTime(2026, 11, 21), '09:00');
    final inProgress = appt('in-progress', DateTime(2026, 11, 20), '11:00');
    final ended = appt('ended', DateTime(2026, 11, 20), '10:00');
    final old = appt('old', DateTime(2026, 10, 1), '09:00');
    final cancelledFuture = appt('cancelled', DateTime(2026, 12, 1), '09:00', status: 'cancelled');
    final completed = appt('completed', DateTime(2026, 11, 5), '09:00', status: 'completed');
    final all = [later, old, soon, cancelledFuture, inProgress, completed, ended];

    test('upcoming: confirmed and not ended, soonest first', () {
      expect(upcomingOf(all, now).map((a) => a.id), ['in-progress', 'soon', 'later']);
    });

    test('past: ended, cancelled (even future) and completed, newest first', () {
      expect(pastOf(all, now).map((a) => a.id), ['cancelled', 'ended', 'completed', 'old']);
    });

    test('next appointment: the soonest upcoming, in progress included; null when none', () {
      expect(nextAppointmentOf(all, now)!.id, 'in-progress');
      expect(nextAppointmentOf([ended, old, cancelledFuture], now), isNull);
      expect(nextAppointmentOf(const [], now), isNull);
    });
  });

  test('cardTypeOf', () {
    expect(cardTypeOf(appt('a', DateTime(2026, 1, 1), '09:00')), AppointmentCardType.inClinic);
    expect(cardTypeOf(appt('b', DateTime(2026, 1, 1), '09:00', type: AppointmentType.video)),
        AppointmentCardType.video);
  });

  group('booking (decision AR)', () {
    test('slotStart: clinic day + "HH:MM" as an exact instant', () {
      expect(slotStart(DateTime(2026, 11, 20), '14:00'), myt(2026, 11, 20, 14));
      expect(slotStart(DateTime(2026, 11, 20), '09:30:00'), myt(2026, 11, 20, 9, 30));
    });

    test('clinicToday follows the clinic calendar, not UTC', () {
      // 23:30 UTC on the 19th is 07:30 on the 20th in Malaysia.
      expect(clinicToday(DateTime.utc(2026, 11, 19, 23, 30)), DateTime(2026, 11, 20));
      expect(clinicToday(myt(2026, 11, 20, 23, 59)), DateTime(2026, 11, 20));
    });

    test('the window is today + 90 days', () {
      expect(lastBookableDay(myt(2026, 11, 17, 10)), DateTime(2027, 2, 15));
    });

    test('slots that have started are dropped; no lead time', () {
      const free = ['09:00', '10:00', '11:00', '12:00'];
      final day = DateTime(2026, 11, 20);
      expect(slotsNotStarted(day, free, myt(2026, 11, 20, 10)), ['11:00', '12:00'], reason: '10:00 has started');
      expect(slotsNotStarted(day, free, myt(2026, 11, 20, 10, 59)), ['11:00', '12:00']);
      expect(slotsNotStarted(day, free, myt(2026, 11, 19, 18)), free, reason: 'another day: all kept');
    });
  });
}
