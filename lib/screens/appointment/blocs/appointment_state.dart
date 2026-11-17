import 'package:appointment_repository/appointment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';

/// The list and cancelling. Booking and rescheduling live in BookingCubit
/// (decision AR).
enum AppointmentStatus { initial, loading, success, error, cancelling, cancelSuccess }

/// What failed, so screens show their own readable copy instead of
/// [AppointmentState.errorMessage] (kept for logs only).
enum AppointmentFailure {
  /// The list couldn't load: the Appointments tab shows an error view.
  load,

  /// A cancel failed: the list stays, a SnackBar says so.
  cancel,
}

class AppointmentState extends Equatable {
  final AppointmentStatus status;
  final List<Appointment> appointments;
  final String? errorMessage;

  /// Set with [AppointmentStatus.error]; cleared on the next state.
  final AppointmentFailure? failure;

  /// The clinic's details (decision AP); null when not set or not loaded.
  final ClinicSettings? clinic;

  const AppointmentState({
    this.status = AppointmentStatus.initial,
    this.appointments = const [],
    this.errorMessage,
    this.failure,
    this.clinic,
  });

  AppointmentState copyWith({
    AppointmentStatus? status,
    List<Appointment>? appointments,
    String? errorMessage,
    AppointmentFailure? failure,
    ClinicSettings? clinic,
  }) {
    return AppointmentState(
      status: status ?? this.status,
      appointments: appointments ?? this.appointments,
      errorMessage: errorMessage,
      failure: failure,
      clinic: clinic ?? this.clinic,
    );
  }

  /// Confirmed appointments that haven't ended, soonest first (decision AQ).
  List<Appointment> upcoming(DateTime now) => upcomingOf(appointments, now);

  /// Ended, cancelled and completed appointments, newest first.
  List<Appointment> past(DateTime now) => pastOf(appointments, now);

  @override
  List<Object?> get props => [status, appointments, errorMessage, failure, clinic];
}
