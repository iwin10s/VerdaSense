part of 'home_bloc.dart';

enum HomeStatus { initial, loading, success, failure }

class HomeState extends Equatable {
  final HomeStatus status;
  final List<WoundImageModel> wounds;

  /// [wounds] grouped by site, newest site first (wound_sites.dart).
  final List<WoundSiteSummary> sites;
  final String? errorMessage;

  /// The soonest confirmed appointment that hasn't ended yet; null when
  /// there is none (or before appointments have loaded).
  final Appointment? nextAppointment;

  /// The clinic's details (decision AQ); null when not set or not loaded.
  final ClinicSettings? clinic;

  const HomeState({
    required this.status,
    required this.wounds,
    this.sites = const [],
    this.errorMessage,
    this.nextAppointment,
    this.clinic,
  });

  const HomeState.initial()
      : status = HomeStatus.initial,
        wounds = const [],
        sites = const [],
        errorMessage = null,
        nextAppointment = null,
        clinic = null;

  HomeState copyWith({
    HomeStatus? status,
    List<WoundImageModel>? wounds,
    List<WoundSiteSummary>? sites,
    String? errorMessage,
  }) {
    return HomeState(
      status: status ?? this.status,
      wounds: wounds ?? this.wounds,
      sites: sites ?? this.sites,
      errorMessage: errorMessage ?? this.errorMessage,
      nextAppointment: nextAppointment,
      clinic: clinic,
    );
  }

  /// A copy with [next] (which may be null; copyWith can't clear a field).
  HomeState withNextAppointment(Appointment? next) => HomeState(
        status: status,
        wounds: wounds,
        sites: sites,
        errorMessage: errorMessage,
        nextAppointment: next,
        clinic: clinic,
      );

  /// A copy with [clinic] (which may be null).
  HomeState withClinic(ClinicSettings? clinic) => HomeState(
        status: status,
        wounds: wounds,
        sites: sites,
        errorMessage: errorMessage,
        nextAppointment: nextAppointment,
        clinic: clinic,
      );

  /// The newest dated check across all wound sites ("Last check: …"); null
  /// when no check has a date.
  DateTime? get lastCheckAt {
    DateTime? latest;
    for (final w in wounds) {
      final at = w.createdAt;
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    return latest;
  }

  @override
  List<Object?> get props => [status, wounds, sites, errorMessage, nextAppointment, clinic];
}


