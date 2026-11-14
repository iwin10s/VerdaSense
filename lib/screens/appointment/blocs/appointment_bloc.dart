import 'dart:async';
import 'package:appointment_repository/appointment_repository.dart';
import 'package:bloc/bloc.dart';
import 'appointment_event.dart';
import 'appointment_state.dart';

class AppointmentBloc extends Bloc<AppointmentEvent, AppointmentState> {
  final AppointmentRepository _appointmentRepository;
  StreamSubscription? _appointmentSubscription;

  AppointmentBloc({required AppointmentRepository appointmentRepository})
      : _appointmentRepository = appointmentRepository,
        super(const AppointmentState()) {
    on<AppointmentFetchRequested>(_onFetchRequested);
    on<AppointmentBookRequested>(_onBookRequested);
    on<AppointmentCancelRequested>(_onCancelRequested);
  }

  void _onFetchRequested(
      AppointmentFetchRequested event, Emitter<AppointmentState> emit) async {
    emit(state.copyWith(status: AppointmentStatus.loading));
    try {
      await emit.forEach<List<Appointment>>(
        _appointmentRepository.getAppointments(),
        onData: (appointments) => state.copyWith(
          status: AppointmentStatus.success,
          appointments: appointments,
        ),
        onError: (error, stackTrace) => state.copyWith(
          status: AppointmentStatus.error,
          errorMessage: error.toString(),
        ),
      );
    } catch (e) {
      emit(state.copyWith(
          status: AppointmentStatus.error, errorMessage: e.toString()));
    }
  }

  Future<void> _onBookRequested(
      AppointmentBookRequested event, Emitter<AppointmentState> emit) async {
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
          status: AppointmentStatus.error, errorMessage: e.toString()));
    }
  }

  Future<void> _onCancelRequested(
      AppointmentCancelRequested event, Emitter<AppointmentState> emit) async {
    emit(state.copyWith(status: AppointmentStatus.cancelling));
    try {
      await _appointmentRepository.cancelAppointment(event.appointmentId);
      emit(state.copyWith(
        status: AppointmentStatus.cancelSuccess,
        // The appointments stream doesn't update live (no realtime), so mark
        // the cancelled one locally; it moves to History straight away.
        appointments: [
          for (final a in state.appointments)
            a.id == event.appointmentId ? a.copyWith(status: 'cancelled') : a,
        ],
      ));
    } catch (e) {
      emit(state.copyWith(
          status: AppointmentStatus.error, errorMessage: e.toString()));
    }
  }

  @override
  Future<void> close() {
    _appointmentSubscription?.cancel();
    return super.close();
  }
}
