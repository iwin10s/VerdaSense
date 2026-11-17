import 'dart:async';
import 'dart:developer';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:bloc/bloc.dart';
import 'appointment_event.dart';
import 'appointment_state.dart';

class AppointmentBloc extends Bloc<AppointmentEvent, AppointmentState> {
  final AppointmentRepository _appointmentRepository;
  StreamSubscription<List<Appointment>>? _appointmentSubscription;

  AppointmentBloc({required AppointmentRepository appointmentRepository})
      : _appointmentRepository = appointmentRepository,
        super(const AppointmentState()) {
    on<AppointmentFetchRequested>(_onFetchRequested);
    on<AppointmentBookRequested>(_onBookRequested);
    on<AppointmentCancelRequested>(_onCancelRequested);
    on<AppointmentsUpdated>(
      (event, emit) => emit(state.copyWith(status: AppointmentStatus.success, appointments: event.appointments)),
    );
    on<AppointmentsLoadFailed>(
      (event, emit) => emit(state.copyWith(
        status: AppointmentStatus.error,
        failure: AppointmentFailure.load,
        errorMessage: event.message,
      )),
    );
  }

  /// (Re)loads the list and the clinic details. Realtime is off, so this is
  /// also the refresh after a booking or a cancel (decision AQ): it drops
  /// the old subscription and subscribes again. The list on screen stays
  /// while it reloads.
  Future<void> _onFetchRequested(AppointmentFetchRequested event, Emitter<AppointmentState> emit) async {
    if (state.appointments.isEmpty) emit(state.copyWith(status: AppointmentStatus.loading));

    await _appointmentSubscription?.cancel();
    _appointmentSubscription = _appointmentRepository.getAppointments().listen(
      (appointments) => add(AppointmentsUpdated(appointments)),
      onError: (Object error) => add(AppointmentsLoadFailed(error.toString())),
    );

    // A missing clinic only hides the clinic line and its actions.
    try {
      final clinic = await _appointmentRepository.getClinicSettings();
      if (clinic != null) {
        emit(state.copyWith(
          status: state.status,
          clinic: clinic,
          failure: state.failure,
          errorMessage: state.errorMessage,
        ));
      }
    } catch (e) {
      log('Clinic settings not loaded: $e');
    }
  }

  Future<void> _onBookRequested(AppointmentBookRequested event, Emitter<AppointmentState> emit) async {
    emit(state.copyWith(status: AppointmentStatus.booking));
    try {
      await _appointmentRepository.bookAppointment(
        date: event.date,
        time: event.time,
        patientName: event.patientName,
        phone: event.phone,
      );
      emit(state.copyWith(status: AppointmentStatus.bookSuccess));
    } catch (e) {
      emit(state.copyWith(
        status: AppointmentStatus.error,
        failure: AppointmentFailure.book,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onCancelRequested(AppointmentCancelRequested event, Emitter<AppointmentState> emit) async {
    emit(state.copyWith(status: AppointmentStatus.cancelling));
    try {
      await _appointmentRepository.cancelAppointment(event.appointmentId);
      emit(state.copyWith(
        status: AppointmentStatus.cancelSuccess,
        // Mark it cancelled at once (it moves to Past), then reload.
        appointments: [
          for (final a in state.appointments)
            a.id == event.appointmentId ? a.copyWith(status: 'cancelled') : a,
        ],
      ));
      add(const AppointmentFetchRequested());
    } catch (e) {
      emit(state.copyWith(
        status: AppointmentStatus.error,
        failure: AppointmentFailure.cancel,
        errorMessage: e.toString(),
      ));
    }
  }

  @override
  Future<void> close() {
    _appointmentSubscription?.cancel();
    return super.close();
  }
}
