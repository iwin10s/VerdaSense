import 'models/appointment.dart';

abstract class AppointmentRepository {
  /// Stream of all appointments for the current user, ordered by date.
  Stream<List<Appointment>> getAppointments();

  /// Book a new appointment
  Future<Appointment> bookAppointment({
    required DateTime date,
    required String time,
    required String patientName,
    required String phone,
  });

  /// Cancel an appointment
  Future<void> cancelAppointment(String id);
}
