import 'dart:async';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:home_repository/home_repository.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart' as appointment_time;
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

part 'home_event.dart';
part 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {

  final HomeRepository _homeRepository;
  final AppointmentRepository _appointmentRepository;

  /// The clock for "not in the past" (injectable for tests).
  final DateTime Function() _now;
  StreamSubscription<List<WoundImageModel>>? _woundSubscription;
  StreamSubscription<List<Appointment>>? _appointmentSubscription;

  HomeBloc({
    required HomeRepository homeRepository,
    required AppointmentRepository appointmentRepository,
    DateTime Function()? now,
  })  : _homeRepository = homeRepository,
        _appointmentRepository = appointmentRepository,
        _now = now ?? DateTime.now,
        super(const HomeState.initial()) {
    on<HomeStarted>(_onStarted);
    on<HomeRefreshRequested>(_onRefresh);
    on<_HomeAppointmentsUpdated>(_onAppointmentsUpdated);
    on<_HomeFailed>(
      (event, emit) => emit(state.copyWith(status: HomeStatus.failure, errorMessage: event.message)),
    );

    on<_HomeWoundsUpdated>((event, emit) {
      emit(state.copyWith(
        status: HomeStatus.success,
        wounds: event.wounds,
        sites: groupWoundSites(event.wounds),
      ));
    });
  }

  Future<void> _onStarted(HomeStarted event, Emitter<HomeState> emit) async {
    emit(state.copyWith(status: HomeStatus.loading));
    
    try{
      final homeData = await _homeRepository.fetchHomeData();

      // cancel old subscription if any
      await _woundSubscription?.cancel();

      // Listen to the wounds stream. Errors go through an event: emit can't
      // be called after this handler has returned.
      _woundSubscription = homeData.recentWounds.listen(
        (wounds) {
          add(_HomeWoundsUpdated(wounds));
        },
        onError: (Object error) => add(_HomeFailed(error.toString())),
      );

      // Next appointment (Batch IA-6). A failure here only hides it.
      await _appointmentSubscription?.cancel();
      _appointmentSubscription = _appointmentRepository.getAppointments().listen(
        (appointments) => add(_HomeAppointmentsUpdated(appointments)),
        onError: (Object _) => add(const _HomeAppointmentsUpdated([])),
      );

      // Clinic details for the card's clinic line and actions (decision
      // AQ). Missing ones only hide those.
      try {
        emit(state.withClinic(await _appointmentRepository.getClinicSettings()));
      } catch (_) {
        // Keep whatever was loaded before.
      }

    } catch (e) {
      emit(state.copyWith(status: HomeStatus.failure, errorMessage: e.toString()));
    }
  }

  Future<void> _onRefresh(HomeRefreshRequested event, Emitter<HomeState> emit) async {
    add(HomeStarted());
  }

  void _onAppointmentsUpdated(_HomeAppointmentsUpdated event, Emitter<HomeState> emit) {
    emit(state.withNextAppointment(nextAppointmentOf(event.appointments, _now())));
  }

  /// The soonest confirmed appointment that hasn't ended yet (start + 1
  /// hour, clinic time; decision AQ), or null. An appointment in progress
  /// stays the next one.
  static Appointment? nextAppointmentOf(List<Appointment> appointments, DateTime now) =>
      appointment_time.nextAppointmentOf(appointments, now);

  /// Start of [a] as an exact instant (date + time at +08:00).
  static DateTime startOf(Appointment a) => appointment_time.appointmentStart(a);

  // cancel the stream subscriptions after the HomeBloc is disposed
  @override
  Future<void> close() {
    _woundSubscription?.cancel();
    _appointmentSubscription?.cancel();
    return super.close();
  }
}


