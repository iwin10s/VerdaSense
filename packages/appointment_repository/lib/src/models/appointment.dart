import 'package:equatable/equatable.dart';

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
    };
  }

  @override
  List<Object?> get props => [id, userId, date, time, patientName, phone, googleEventId, meetLink, status, createdAt];
}
