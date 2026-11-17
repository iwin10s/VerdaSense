part of 'dashboard_bloc.dart';

abstract class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

class DashboardStarted extends DashboardEvent {
  const DashboardStarted();
}

class DashboardRefreshRequested extends DashboardEvent {
  const DashboardRefreshRequested();
}

class DashboardWoundTypeSelected extends DashboardEvent {
  final String woundType;
  const DashboardWoundTypeSelected(this.woundType);

  @override
  List<Object?> get props => [woundType];
}

class DashboardCleared extends DashboardEvent {
  const DashboardCleared();
}

/// Sign [check]'s outline and tissue map (once, until the list reloads).
class DashboardCheckLayersRequested extends DashboardEvent {
  final WoundImageModel check;
  const DashboardCheckLayersRequested(this.check);

  @override
  List<Object?> get props => [check.originalImageName];
}
