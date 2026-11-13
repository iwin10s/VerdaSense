part of 'dashboard_bloc.dart';

enum DashboardStatus { initial, loading, success, failure }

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
