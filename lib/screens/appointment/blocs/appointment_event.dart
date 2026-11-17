import 'package:appointment_repository/appointment_repository.dart';
import 'package:equatable/equatable.dart';

abstract class AppointmentEvent extends Equatable {
  const AppointmentEvent();

  @override
  List<Object> get props => [];
}

class AppointmentFetchRequested extends AppointmentEvent {
  const AppointmentFetchRequested();
}

class AppointmentCancelRequested extends AppointmentEvent {
  final String appointmentId;

  const AppointmentCancelRequested({required this.appointmentId});

  @override
  List<Object> get props => [appointmentId];
}

/// Internal: a new list from the appointments stream.
class AppointmentsUpdated extends AppointmentEvent {
  final List<Appointment> appointments;

  const AppointmentsUpdated(this.appointments);

  @override
  List<Object> get props => [appointments];
}

/// Internal: the appointments stream failed.
class AppointmentsLoadFailed extends AppointmentEvent {
  final String message;

  const AppointmentsLoadFailed(this.message);

  @override
  List<Object> get props => [message];
}
