import 'dart:async';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart' show kClinicUtcOffset;

/// [h]:[mi] clinic time (+08:00) as an exact instant.
DateTime myt(int y, int m, int d, int h, [int mi = 0]) => DateTime.utc(y, m, d, h, mi).subtract(kClinicUtcOffset);

Appointment appt(
  String id,
  DateTime date,
  String time, {
  String status = 'confirmed',
  AppointmentType type = AppointmentType.inClinic,
  String? meetLink,
  String? location,
  String? googleEventId = 'evt',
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
      meetLink: meetLink,
      location: location,
      googleEventId: googleEventId,
    );

/// Each getAppointments() call is a new subscription that replays [current]
/// (like Supabase's .stream() with realtime off).
class FakeAppointmentRepository implements AppointmentRepository {
  List<Appointment> current = const [];
  Object? loadError;
  ClinicSettings? clinic;
  Object? cancelError;
  Object? bookError;
  int subscriptions = 0;
  final List<String> cancelled = [];

  /// Free times per clinic day ("2026-11-20" → ["09:00", …]).
  Map<String, List<String>> slots = {};
  Object? slotsError;

  /// Completes a day's slots request by hand (stale-response tests).
  final Map<String, Completer<List<String>>> slotGates = {};
  final List<String> slotRequests = [];

  /// Holds book and reschedule until completed (submitting state).
  Completer<void>? submitGate;

  bool inviteSent = true;
  final List<({DateTime date, String time, AppointmentType type, String name, String phone})> booked = [];
  Object? rescheduleError;
  final List<({String id, DateTime date, String time})> rescheduled = [];

  static String day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<List<String>> getAvailableSlots(DateTime date) async {
    final key = day(date);
    slotRequests.add(key);
    final gate = slotGates[key];
    if (gate != null) return gate.future;
    final error = slotsError;
    if (error != null) throw error;
    return slots[key] ?? const [];
  }

  @override
  Future<Appointment> rescheduleAppointment({required String id, required DateTime date, required String time}) async {
    await submitGate?.future;
    final error = rescheduleError;
    if (error != null) throw error;
    rescheduled.add((id: id, date: date, time: time));
    final old = current.firstWhere((a) => a.id == id, orElse: () => appt(id, date, time));
    final moved = old.copyWith(date: date, time: '$time:00');
    current = [for (final a in current) a.id == id ? moved : a];
    return moved;
  }

  @override
  Stream<List<Appointment>> getAppointments() {
    subscriptions++;
    final error = loadError;
    if (error != null) return Stream.error(error);
    return Stream.value(current);
  }

  @override
  Future<ClinicSettings?> getClinicSettings() async => clinic;

  @override
  Future<void> cancelAppointment(String id) async {
    final error = cancelError;
    if (error != null) throw error;
    cancelled.add(id);
    current = [for (final a in current) a.id == id ? a.copyWith(status: 'cancelled') : a];
  }

  @override
  Future<BookingResult> bookAppointment({
    required DateTime date,
    required String time,
    required String patientName,
    required String phone,
    AppointmentType type = AppointmentType.inClinic,
  }) async {
    await submitGate?.future;
    final error = bookError;
    if (error != null) throw error;
    booked.add((date: date, time: time, type: type, name: patientName, phone: phone));
    final a = appt('new-${booked.length}', date, '$time:00',
        type: type,
        meetLink: type == AppointmentType.video ? 'https://meet.google.com/abc-defg-hij' : null,
        location: type == AppointmentType.inClinic ? 'Universiti Malaya, 50603 Kuala Lumpur' : null);
    current = [...current, a];
    return BookingResult(appointment: a, inviteSent: inviteSent, inviteEmail: inviteSent ? 'pat@example.com' : null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
