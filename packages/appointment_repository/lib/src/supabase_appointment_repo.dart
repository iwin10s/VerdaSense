import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'appointment_repo.dart';
import 'models/models.dart';

class SupabaseAppointmentRepo implements AppointmentRepository {
  final SupabaseClient _supabase;

  SupabaseAppointmentRepo(this._supabase);

  static String _dateStr(DateTime date) =>
      "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

  @override
  Stream<List<Appointment>> getAppointments() {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      log('Warning: getAppointments called with no user logged in.');
      return Stream.value([]);
    }

    return _supabase
        .from('appointments')
        .stream(primaryKey: ['id'])
        .eq('user_id', user.id)
        .order('date', ascending: true)
        .order('time', ascending: true)
        .map((records) {
      return records.map((record) => Appointment.fromDocument(record)).toList();
    });
  }

  /// Calls an appointment edge function. Non-2xx responses throw
  /// [FunctionException]; map them to [SlotTakenException] (code
  /// 'slot_taken') or [AppointmentRequestException].
  Future<dynamic> _invoke(String name, Map<String, dynamic> body) async {
    try {
      final response = await _supabase.functions.invoke(name, body: body);
      return response.data;
    } on FunctionException catch (e) {
      final details = e.details;
      final code = details is Map ? details['code'] : null;
      if (code == 'slot_taken') throw const SlotTakenException();
      final message = details is Map ? (details['error']?.toString() ?? '') : (details?.toString() ?? '');
      throw AppointmentRequestException(message.isEmpty ? (e.reasonPhrase ?? 'Request failed') : message,
          status: e.status);
    }
  }

  @override
  Future<List<String>> getAvailableSlots(DateTime date) async {
    try {
      final data = await _invoke('get-slots', {'date': _dateStr(date)});
      final available = data is Map ? data['available'] : null;
      if (available is! List) {
        throw const AppointmentRequestException('Unexpected get-slots response');
      }
      return List<String>.from(available);
    } catch (e, st) {
      log('Error loading slots: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<BookingResult> bookAppointment({
    required DateTime date,
    required String time,
    required String patientName,
    required String phone,
    AppointmentType type = AppointmentType.inClinic,
  }) async {
    try {
      if (_supabase.auth.currentUser == null) {
        throw const AppointmentRequestException('User must be logged in to book an appointment');
      }
      // The function takes the user id and guest email from the session,
      // never from the body.
      final data = await _invoke('book-slot', {
        'date': _dateStr(date),
        'time': time,
        'patientName': patientName,
        'phone': phone,
        'type': type.value,
      });
      return BookingResult(
        appointment: Appointment.fromDocument(Map<String, dynamic>.from(data['appointment'] as Map)),
        inviteSent: data['inviteSent'] == true,
        inviteEmail: data['inviteEmail'] as String?,
      );
    } catch (e, st) {
      log('Error booking appointment: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<Appointment> rescheduleAppointment({
    required String id,
    required DateTime date,
    required String time,
  }) async {
    try {
      final data = await _invoke('reschedule-slot', {
        'appointmentId': id,
        'date': _dateStr(date),
        'time': time,
      });
      return Appointment.fromDocument(Map<String, dynamic>.from(data['appointment'] as Map));
    } catch (e, st) {
      log('Error rescheduling appointment: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<void> cancelAppointment(String id) async {
    try {
      // The cancel-slot edge function deletes the Google Calendar event (so
      // the slot can be booked again; the guest gets Google's cancellation
      // email) and then marks the row cancelled.
      await _invoke('cancel-slot', {'appointmentId': id});
    } catch (e, st) {
      log('Error cancelling appointment: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<ClinicSettings?> getClinicSettings() async {
    try {
      final row = await _supabase.from('clinic_settings').select('name, address, phone, maps_url').maybeSingle();
      return row == null ? null : ClinicSettings.fromDocument(row);
    } catch (e, st) {
      log('Error loading clinic settings: $e\n$st');
      rethrow;
    }
  }
}
