part of 'dashboard_bloc.dart';

enum DashboardStatus { initial, loading, success, failure }

/// How many recent checks Progress shows before "View all" (decision F).
const int kRecentChecksCount = 5;

class DashboardState extends Equatable {
  final DashboardStatus status;
  final List<WoundImageModel> allWounds;
  final List<WoundImageModel> filteredWounds;
  final List<String> woundTypes;
  final String? selectedWoundType;
  final String? errorMessage;

  const DashboardState({
    this.status = DashboardStatus.initial,
    this.allWounds = const [],
    this.filteredWounds = const [],
    this.woundTypes = const [],
    this.selectedWoundType,
    this.errorMessage,
  });

  /// imageName -> estimated tissue composition, for filtered wounds that have one.
  Map<String, TissueComposition> get filteredTissueCompositions => {
        for (final w in filteredWounds)
          if (w.tissueComposition != null)
            w.originalImageName: w.tissueComposition!,
      };

  /// Checks for [selectedWoundType], newest first.
  List<WoundImageModel> get checksNewestFirst => filteredWounds.reversed.toList();

  /// The newest [kRecentChecksCount] checks for [selectedWoundType].
  List<WoundImageModel> get recentChecks =>
      checksNewestFirst.take(kRecentChecksCount).toList();

  /// Every check for [site], newest first (used by Wound history).
  List<WoundImageModel> checksForSite(String site) =>
      allWounds.where((w) => woundSiteOf(w) == site).toList()
        ..sort((a, b) {
          if (a.createdAt == null && b.createdAt == null) return 0;
          if (a.createdAt == null) return 1;
          if (b.createdAt == null) return -1;
          return b.createdAt!.compareTo(a.createdAt!);
        });

  /// The measured area trend of [site] (Batch T-c). `DashboardBloc` users map
  /// it 1:1 to the component's `AreaTrend`; shown from Batch 6 (decision AL).
  MeasuredAreaTrend areaTrendForSite(String site) => areaTrendOf(checksForSite(site));

  @override
  List<Object?> get props => [
        status,
        allWounds,
        filteredWounds,
        woundTypes,
        selectedWoundType,
        errorMessage,
      ];
}
