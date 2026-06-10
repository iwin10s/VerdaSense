import 'package:appointment_repository/appointment_repository.dart';
import 'package:equatable/equatable.dart';

enum AppointmentStatus { initial, loading, success, error, booking, bookSuccess, cancelling, cancelSuccess }

class AppointmentState extends Equatable {
  final AppointmentStatus status;
  final List<Appointment> appointments;
  final String? errorMessage;

  const AppointmentState({
    this.status = AppointmentStatus.initial,
    this.appointments = const [],
    this.errorMessage,
  });

  AppointmentState copyWith({
    AppointmentStatus? status,
    List<Appointment>? appointments,
    String? errorMessage,
  }) {
    return AppointmentState(
      status: status ?? this.status,
      appointments: appointments ?? this.appointments,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, appointments, errorMessage];
}
