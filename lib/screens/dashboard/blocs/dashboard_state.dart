part of 'dashboard_bloc.dart';

enum DashboardStatus { initial, loading, success, failure }

/// How many recent checks Progress shows before "View all" (decision F).
const int kRecentChecksCount = 5;

/// A check's outline and tissue-map links, signed when the check is shown
/// (getWounds signs photos only; release checklist → Performance).
class CheckLayers extends Equatable {
  const CheckLayers({this.outlineUrl, this.tissueMapUrl, this.loading = false});

  /// Still signing.
  const CheckLayers.loading() : this(loading: true);

  final String? outlineUrl;
  final String? tissueMapUrl;
  final bool loading;

  @override
  List<Object?> get props => [outlineUrl, tissueMapUrl, loading];
}

class DashboardState extends Equatable {
  final DashboardStatus status;
  final List<WoundImageModel> allWounds;
  final List<WoundImageModel> filteredWounds;
  final List<String> woundTypes;
  final String? selectedWoundType;
  final String? errorMessage;

  /// Image name → its signed outline / tissue map (see [CheckLayers]).
  /// Cleared when the list reloads, so links stay fresh.
  final Map<String, CheckLayers> checkLayers;

  /// Check id (`WoundImageModel.id`) → the doctor's note on that check.
  /// Empty until notes load, or when they can't (every check then reads
  /// "Awaiting review").
  final Map<String, DoctorNote> notesByCheckId;

  const DashboardState({
    this.status = DashboardStatus.initial,
    this.allWounds = const [],
    this.filteredWounds = const [],
    this.woundTypes = const [],
    this.selectedWoundType,
    this.errorMessage,
    this.checkLayers = const {},
    this.notesByCheckId = const {},
  });

  /// The doctor's note on [check], or null (no note, or an unsaved check).
  DoctorNote? noteFor(WoundImageModel check) {
    final id = check.id;
    return id == null ? null : notesByCheckId[id];
  }

  /// The note on [site]'s newest check that has one (Progress; owner
  /// decision B, 7 Dec 2026). Undated checks come last, as in the history.
  DoctorNote? latestNoteForSite(String site) {
    for (final check in checksForSite(site)) {
      final note = noteFor(check);
      if (note != null) return note;
    }
    return null;
  }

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
        checkLayers,
        notesByCheckId,
      ];
}
