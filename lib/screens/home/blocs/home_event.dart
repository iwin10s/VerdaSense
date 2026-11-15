part of 'home_bloc.dart';

abstract class HomeEvent extends Equatable {
  const HomeEvent();
  @override
  List<Object?> get props => [];
}

class HomeStarted extends HomeEvent {
  const HomeStarted();
}

class HomeRefreshRequested extends HomeEvent {
  const HomeRefreshRequested();
}

class _HomeWoundsUpdated extends HomeEvent {
  final List<WoundImageModel> wounds;

  const _HomeWoundsUpdated(this.wounds);

  @override
  List<Object?> get props => [wounds];
}

class _HomeAppointmentsUpdated extends HomeEvent {
  final List<Appointment> appointments;

  const _HomeAppointmentsUpdated(this.appointments);

  @override
  List<Object?> get props => [appointments];
}

class _HomeFailed extends HomeEvent {
  final String message;

  const _HomeFailed(this.message);

  @override
  List<Object?> get props => [message];
}
