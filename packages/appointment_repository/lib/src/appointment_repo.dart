import 'models/models.dart';

abstract class AppointmentRepository {
  /// Stream of all appointments for the current user, ordered by date.
  Stream<List<Appointment>> getAppointments();

  /// Free slots on [date] as 'HH:mm' (the `get-slots` edge function).
  Future<List<String>> getAvailableSlots(DateTime date);

  /// Books a slot. [type] defaults to in clinic. Throws
  /// [SlotTakenException] when someone else just took the slot.
  Future<BookingResult> bookAppointment({
    required DateTime date,
    required String time,
    required String patientName,
    required String phone,
    AppointmentType type = AppointmentType.inClinic,
  });

  /// Moves appointment [id] to [date] / [time] (same Calendar event, Meet
  /// link and guests). Throws [SlotTakenException] when the new slot was just
  /// taken; the original appointment is then unchanged.
  Future<Appointment> rescheduleAppointment({
    required String id,
    required DateTime date,
    required String time,
  });

  /// Cancel an appointment
  Future<void> cancelAppointment(String id);

  /// The clinic's details, or null when none are set yet.
  Future<ClinicSettings?> getClinicSettings();
}
