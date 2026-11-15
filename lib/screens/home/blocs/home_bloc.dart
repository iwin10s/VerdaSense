import 'dart:async';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:home_repository/home_repository.dart';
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

  /// The earliest confirmed appointment that hasn't started yet, or null.
  static Appointment? nextAppointmentOf(List<Appointment> appointments, DateTime now) {
    Appointment? next;
    DateTime? nextAt;
    for (final a in appointments) {
      if (a.status != 'confirmed') continue;
      final at = startOf(a);
      if (at.isBefore(now)) continue;
      if (nextAt == null || at.isBefore(nextAt)) {
        next = a;
        nextAt = at;
      }
    }
    return next;
  }

  /// Start time of [a] (its date plus "HH:MM[:SS]"); midnight if the time
  /// can't be read.
  static DateTime startOf(Appointment a) {
    final parts = a.time.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return DateTime(a.date.year, a.date.month, a.date.day, hour, minute);
  }

  // cancel the stream subscriptions after the HomeBloc is disposed
  @override
  Future<void> close() {
    _woundSubscription?.cancel();
    _appointmentSubscription?.cancel();
    return super.close();
  }
}


