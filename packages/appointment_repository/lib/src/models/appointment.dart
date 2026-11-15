import 'package:equatable/equatable.dart';

/// In clinic or video call (decision AP). Stored as `appointment_type`
/// ('in_clinic' | 'video'); a missing or unknown value is [inClinic], so rows
/// from before the column, and the live phase2 app, keep working.
enum AppointmentType {
  inClinic('in_clinic'),
  video('video');

  const AppointmentType(this.value);

  /// The database / edge-function value.
  final String value;

  static AppointmentType fromValue(Object? value) => value == 'video' ? video : inClinic;
}

class Appointment extends Equatable {
  final String id;
  final String userId;
  final DateTime date;
  final String time;
  final String patientName;
  final String phone;
  final String? googleEventId;
  final String? meetLink;
  final String status;
  final DateTime? createdAt;

  /// Missing = in clinic.
  final AppointmentType type;

  /// The clinic address copied at booking time (in clinic only); null for
  /// video calls and older rows.
  final String? location;

  const Appointment({
    required this.id,
    required this.userId,
    required this.date,
    required this.time,
    required this.patientName,
    required this.phone,
    this.googleEventId,
    this.meetLink,
    required this.status,
    this.createdAt,
    this.type = AppointmentType.inClinic,
    this.location,
  });

  Appointment copyWith({
    String? id,
    String? userId,
    DateTime? date,
    String? time,
    String? patientName,
    String? phone,
    String? googleEventId,
    String? meetLink,
    String? status,
    DateTime? createdAt,
    AppointmentType? type,
    String? location,
  }) {
    return Appointment(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      date: date ?? this.date,
      time: time ?? this.time,
      patientName: patientName ?? this.patientName,
      phone: phone ?? this.phone,
      googleEventId: googleEventId ?? this.googleEventId,
      meetLink: meetLink ?? this.meetLink,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      type: type ?? this.type,
      location: location ?? this.location,
    );
  }

  factory Appointment.fromDocument(Map<String, dynamic> doc) {
    return Appointment(
      id: doc['id'] as String,
      userId: doc['user_id'] as String,
      date: DateTime.parse(doc['date'] as String),
      time: doc['time'] as String,
      patientName: doc['patient_name'] as String,
      phone: doc['phone'] as String,
      googleEventId: doc['google_event_id'] as String?,
      meetLink: doc['meet_link'] as String?,
      status: doc['status'] as String,
      createdAt: doc['created_at'] != null ? DateTime.parse(doc['created_at'] as String) : null,
      type: AppointmentType.fromValue(doc['appointment_type']),
      location: doc['location'] as String?,
    );
  }

  Map<String, dynamic> toDocument() {
    return {
      'id': id,
      'user_id': userId,
      'date': "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}",
      'time': time,
      'patient_name': patientName,
      'phone': phone,
      'google_event_id': googleEventId,
      'meet_link': meetLink,
      'status': status,
      'appointment_type': type.value,
      'location': location,
    };
  }

  @override
  List<Object?> get props =>
      [id, userId, date, time, patientName, phone, googleEventId, meetLink, status, createdAt, type, location];
}
