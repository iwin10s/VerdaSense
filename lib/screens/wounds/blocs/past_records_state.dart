part of 'past_records_bloc.dart';

enum PastRecordsStatus { initial, loading, success, failure }

class PastRecordsState extends Equatable {
  final PastRecordsStatus status;
  final List<WoundImageModel> wounds;

  /// [wounds] grouped by site (wound_sites.dart).
  final List<WoundSiteSummary> sites;
  final Map<String, String> tissueUrls; // Map of imageName -> tissueUrl
  final String? errorMessage;

  const PastRecordsState({
    required this.status,
    required this.wounds,
    this.sites = const [],
    this.tissueUrls = const {},
    this.errorMessage,
  });

  const PastRecordsState.initial()
      : status = PastRecordsStatus.initial,
        wounds = const [],
        sites = const [],
        tissueUrls = const {},
        errorMessage = null;

  PastRecordsState copyWith({
    PastRecordsStatus? status,
    List<WoundImageModel>? wounds,
    List<WoundSiteSummary>? sites,
    Map<String, String>? tissueUrls,
    String? errorMessage,
  }) {
    return PastRecordsState(
      status: status ?? this.status,
      wounds: wounds ?? this.wounds,
      sites: sites ?? this.sites,
      tissueUrls: tissueUrls ?? this.tissueUrls,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  /// Checks for [site] (newest first), or every check when [site] is null.
  List<WoundImageModel> checksFor(String? site) {
    if (site == null) return wounds;
    for (final s in sites) {
      if (s.site == site) return s.checks;
    }
    return const [];
  }

  @override
  List<Object?> get props => [status, wounds, sites, tissueUrls, errorMessage];
}

