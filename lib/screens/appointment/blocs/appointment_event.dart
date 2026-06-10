import 'package:equatable/equatable.dart';

abstract class AppointmentEvent extends Equatable {
  const AppointmentEvent();

  @override
  List<Object> get props => [];
}

class AppointmentFetchRequested extends AppointmentEvent {
  const AppointmentFetchRequested();
}

class AppointmentBookRequested extends AppointmentEvent {
  final DateTime date;
  final String time;
  final String patientName;
  final String phone;

  const AppointmentBookRequested({
    required this.date,
    required this.time,
    required this.patientName,
    required this.phone,
  });

  @override
  List<Object> get props => [date, time, patientName, phone];
}

class AppointmentCancelRequested extends AppointmentEvent {
  final String appointmentId;

  const AppointmentCancelRequested({required this.appointmentId});

  @override
  List<Object> get props => [appointmentId];
}
