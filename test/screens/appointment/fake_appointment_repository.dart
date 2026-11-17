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
    final error = bookError;
    if (error != null) throw error;
    throw UnimplementedError();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
