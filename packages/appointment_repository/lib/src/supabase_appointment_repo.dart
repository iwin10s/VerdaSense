import 'dart:developer';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'appointment_repo.dart';
import 'models/appointment.dart';

class SupabaseAppointmentRepo implements AppointmentRepository {
  final SupabaseClient _supabase;
  final _uuid = const Uuid();

  SupabaseAppointmentRepo(this._supabase);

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

  @override
  Future<Appointment> bookAppointment({
    required DateTime date,
    required String time,
    required String patientName,
    required String phone,
  }) async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) {
        throw Exception('User must be logged in to book an appointment');
      }

      final dateStr = "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

      // Call the book-slot edge function instead of directly inserting
      final response = await _supabase.functions.invoke(
        'book-slot',
        body: {
          'date': dateStr,
          'time': time,
          'patientName': patientName,
          'phone': phone,
          'userId': user.id,
        },
      );

      if (response.status != 200) {
        throw Exception(response.data['error'] ?? 'Unknown error booking appointment');
      }

      return Appointment.fromDocument(response.data['appointment']);
    } catch (e, st) {
      log('Error booking appointment: $e\\n$st');
      rethrow;
    }
  }

  @override
  Future<void> cancelAppointment(String id) async {
    try {
      // The cancel-slot edge function deletes the Google Calendar event (so
      // the slot can be booked again) and then marks the row cancelled.
      final response = await _supabase.functions.invoke(
        'cancel-slot',
        body: {'appointmentId': id},
      );

      if (response.status != 200) {
        throw Exception(response.data['error'] ?? 'Unknown error cancelling appointment');
      }
    } catch (e, st) {
      log('Error cancelling appointment: $e\\n$st');
      rethrow;
    }
  }
}
