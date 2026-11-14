part of 'home_bloc.dart';

enum HomeStatus { initial, loading, success, failure }

class HomeState extends Equatable {
  final HomeStatus status;
  final List<WoundImageModel> wounds;

  /// [wounds] grouped by site, newest site first (wound_sites.dart).
  final List<WoundSiteSummary> sites;
  final String? errorMessage;

  const HomeState({
    required this.status,
    required this.wounds,
    this.sites = const [],
    this.errorMessage,
  });

  const HomeState.initial()
      : status = HomeStatus.initial,
        wounds = const [],
        sites = const [],
        errorMessage = null;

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
    );
  }

  @override
  List<Object?> get props => [status, wounds, sites, errorMessage];
}


