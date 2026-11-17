import 'package:appointment_repository/appointment_repository.dart';
import 'package:verdasense/components/components.dart';

/// Appointment times (decision AQ). Pure Dart; used by AppointmentBloc,
/// HomeBloc and the screens that map appointments to [AppointmentCard].
///
/// - `date` + `time` in the database are clinic time, Malaysia (+08:00),
///   the same as the edge functions. They become an exact instant here, so
///   "has it ended" doesn't depend on the phone's time zone. Cards then show
///   that instant in the phone's local time, like the Google invite.
/// - An appointment ends one slot length after it starts. It stays upcoming
///   (and "Today") until it ends, so Join call / Directions are still there
///   while it's in progress.

/// The clinic's offset from UTC (Malaysia, no daylight saving).
const Duration kClinicUtcOffset = Duration(hours: 8);

/// Length of one slot (get-slots / book-slot).
const Duration kAppointmentLength = Duration(hours: 1);

/// Start of [a] as an exact (UTC) instant. Reads "HH:MM" or "HH:MM:SS";
/// an unreadable time counts as midnight clinic time.
DateTime appointmentStart(Appointment a) => slotStart(a.date, a.time);

/// Slot [time] ("HH:MM" or "HH:MM:SS", clinic time) on clinic calendar day
/// [day] (only its year, month and day are used) as an exact instant.
DateTime slotStart(DateTime day, String time) {
  final parts = time.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return DateTime.utc(day.year, day.month, day.day, hour, minute).subtract(kClinicUtcOffset);
}

/// How far ahead the Book screen offers days (decision AR).
const int kBookingWindowDays = 90;

/// [now]'s calendar day in clinic time, as a plain date (local midnight).
DateTime clinicToday(DateTime now) {
  final clinicNow = now.toUtc().add(kClinicUtcOffset);
  return DateTime(clinicNow.year, clinicNow.month, clinicNow.day);
}

/// The last day the Book screen offers.
DateTime lastBookableDay(DateTime now) {
  final first = clinicToday(now);
  return DateTime(first.year, first.month, first.day + kBookingWindowDays);
}

/// Free [slots] ("HH:MM") on [day] that haven't started at [now]; get-slots
/// also returns times that already passed today (decision AR).
List<String> slotsNotStarted(DateTime day, List<String> slots, DateTime now) =>
    [for (final s in slots) if (now.isBefore(slotStart(day, s))) s];

/// End of [a]: start + one slot.
DateTime appointmentEnd(Appointment a) => appointmentStart(a).add(kAppointmentLength);

/// True from the moment [a] ends (start + 1 hour) onwards.
bool hasEnded(Appointment a, DateTime now) => !now.isBefore(appointmentEnd(a));

/// True when [a] is on [now]'s calendar day in clinic time.
bool isClinicToday(Appointment a, DateTime now) {
  final clinicNow = now.toUtc().add(kClinicUtcOffset);
  return a.date.year == clinicNow.year && a.date.month == clinicNow.month && a.date.day == clinicNow.day;
}

/// Confirmed and not yet ended.
bool isUpcoming(Appointment a, DateTime now) => a.status == 'confirmed' && !hasEnded(a, now);

/// Upcoming appointments, soonest first.
List<Appointment> upcomingOf(List<Appointment> all, DateTime now) =>
    [for (final a in all) if (isUpcoming(a, now)) a]
      ..sort((x, y) => appointmentStart(x).compareTo(appointmentStart(y)));

/// Everything else (ended, cancelled, completed), newest first.
List<Appointment> pastOf(List<Appointment> all, DateTime now) =>
    [for (final a in all) if (!isUpcoming(a, now)) a]
      ..sort((x, y) => appointmentStart(y).compareTo(appointmentStart(x)));

/// The soonest upcoming appointment (Home), or null.
Appointment? nextAppointmentOf(List<Appointment> all, DateTime now) {
  final upcoming = upcomingOf(all, now);
  return upcoming.isEmpty ? null : upcoming.first;
}

/// The card status for [a] at [now]. Ended appointments are "Past", never
/// "Completed" (decision AQ).
AppointmentCardStatus cardStatusOf(Appointment a, DateTime now) {
  if (a.status == 'cancelled') return AppointmentCardStatus.cancelled;
  if (!isUpcoming(a, now)) return AppointmentCardStatus.past;
  if (isClinicToday(a, now)) return AppointmentCardStatus.today;
  return AppointmentCardStatus.booked;
}

/// The card type for [a]; a missing type is already in clinic (model).
AppointmentCardType cardTypeOf(Appointment a) =>
    a.type == AppointmentType.video ? AppointmentCardType.video : AppointmentCardType.inClinic;
