import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row([Map<String, dynamic> extra = const {}]) => {
      'id': 'a1',
      'user_id': 'u1',
      'date': '2026-10-23',
      'time': '10:00:00',
      'patient_name': 'Pat',
      'phone': '012',
      'status': 'confirmed',
      ...extra,
    };

void main() {
  group('Appointment type (decision AP)', () {
    test('missing column (older rows, phase2): in clinic', () {
      expect(Appointment.fromDocument(_row()).type, AppointmentType.inClinic);
    });
    test('video / in_clinic / unknown', () {
      expect(Appointment.fromDocument(_row({'appointment_type': 'video'})).type, AppointmentType.video);
      expect(Appointment.fromDocument(_row({'appointment_type': 'in_clinic'})).type, AppointmentType.inClinic);
      expect(Appointment.fromDocument(_row({'appointment_type': 'zoom'})).type, AppointmentType.inClinic);
    });
    test('location copied at booking; round-trips through toDocument', () {
      final a = Appointment.fromDocument(_row({'appointment_type': 'in_clinic', 'location': 'Suite 204'}));
      expect(a.location, 'Suite 204');
      expect(a.toDocument()['appointment_type'], 'in_clinic');
      expect(a.toDocument()['location'], 'Suite 204');
    });
  });

  group('ClinicSettings', () {
    test('blank optional fields become null', () {
      final c = ClinicSettings.fromDocument({'name': 'Wound Care Clinic', 'address': '  ', 'phone': '', 'maps_url': null});
      expect(c.name, 'Wound Care Clinic');
      expect(c.address, isNull);
      expect(c.phone, isNull);
      expect(c.mapsUrl, isNull);
    });
  });
}
