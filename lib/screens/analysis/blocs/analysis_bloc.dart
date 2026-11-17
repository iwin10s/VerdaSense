import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

part 'analysis_event.dart';
part 'analysis_state.dart';

class AnalysisBloc extends Bloc<AnalysisEvent, AnalysisState> {
  final WoundRepository _woundRepository;
  StreamSubscription<List<WoundImageModel>>? _woundSubscription;

  /// Last list from the stream (newest first), so a site change needs no
  /// new subscription.
  List<WoundImageModel> _allWounds = const [];

  /// Site the results are limited to; null = every site.
  String? _site;

  AnalysisBloc({required WoundRepository woundRepository})
      : _woundRepository = woundRepository,
        super(const AnalysisState()) {
    on<AnalysisStarted>(_onStarted);
    on<AnalysisRefreshRequested>(_onRefresh);
    on<AnalysisCleared>(_onCleared);
    on<AnalysisSiteSelected>(_onSiteSelected);
    on<_AnalysisWoundsUpdated>(_onWoundsUpdated);
    on<_AnalysisErrorOccurred>(_onErrorOccurred);
  }

  Future<void> _onStarted(AnalysisStarted event, Emitter<AnalysisState> emit) async {
    // Once per sign-in: a repeat start keeps the running subscription
    // (AnalysisCleared on sign-out resets it; refresh has its own event).
    if (_woundSubscription != null) return;
    await _load(emit);
  }

  /// (Re)subscribes to the wounds stream.
  Future<void> _load(Emitter<AnalysisState> emit) async {
    // Emit a completely fresh state so no previous user's data leaks through
    // while the new subscription loads.
    emit(AnalysisState(status: AnalysisStatus.loading, selectedSite: _site));

    try {
      // Cancel old subscription if any
      await _woundSubscription?.cancel();

      // Listen to the wounds stream
      _woundSubscription = _woundRepository.getWounds().listen(
        (wounds) {
          add(_AnalysisWoundsUpdated(wounds));
        },
        onError: (error) {
          add(_AnalysisErrorOccurred(_humanizeError(error)));
        },
      );
    } catch (e) {
      emit(state.copyWith(
        status: AnalysisStatus.failure,
        errorMessage: _humanizeError(e),
      ));
    }
  }

  Future<void> _onRefresh(AnalysisRefreshRequested event, Emitter<AnalysisState> emit) async {
    await _load(emit);
  }

  Future<void> _onCleared(AnalysisCleared event, Emitter<AnalysisState> emit) async {
    // Reset first, then cancel: until then the next account's start must
    // not see a subscription, and nothing of this account may show.
    final old = _woundSubscription;
    _woundSubscription = null;
    _allWounds = const [];
    _site = null;
    emit(const AnalysisState());
    await old?.cancel();
  }

  void _onSiteSelected(AnalysisSiteSelected event, Emitter<AnalysisState> emit) {
    _site = event.woundType;
    // Before the first load there is nothing to filter yet; the stream's
    // first list will apply the site.
    if (state.status == AnalysisStatus.success) {
      _emitResults(emit);
    } else {
      emit(state.withSelectedSite(_site));
    }
  }

  Future<void> _onWoundsUpdated(
    _AnalysisWoundsUpdated event,
    Emitter<AnalysisState> emit,
  ) async {
    _allWounds = event.wounds;
    _emitResults(emit);
  }

  /// Latest and recent checks for the selected site (or every site). Emits a
  /// fresh state, so a site with no checks shows none (copyWith can't clear).
  void _emitResults(Emitter<AnalysisState> emit) {
    final site = _site;
    final wounds = site == null
        ? _allWounds
        : _allWounds.where((w) => woundSiteOf(w) == site).toList();

    if (wounds.isEmpty) {
      emit(AnalysisState(status: AnalysisStatus.success, selectedSite: site));
      return;
    }

    final latestWound = wounds.first;
    final recentWounds = wounds.take(2).toList();

    // Build the Maps from the pre-populated models
    final recentWoundsOverlayUrls = <String, String>{};
    final recentWoundsTissueUrls = <String, String>{};

    for (final wound in recentWounds) {
      if (wound.overlayUrl != null) {
        recentWoundsOverlayUrls[wound.originalImageName] = wound.overlayUrl!;
      }
      if (wound.tissueUrl != null) {
        recentWoundsTissueUrls[wound.originalImageName] = wound.tissueUrl!;
      }
    }

    emit(AnalysisState(
      status: AnalysisStatus.success,
      latestWound: latestWound,
      latestOverlayUrl: latestWound.overlayUrl,
      latestTissueUrl: latestWound.tissueUrl,
      recentWounds: recentWounds,
      recentWoundsOverlayUrls: recentWoundsOverlayUrls,
      recentWoundsTissueUrls: recentWoundsTissueUrls,
      selectedSite: site,
    ));
  }

  void _onErrorOccurred(
    _AnalysisErrorOccurred event,
    Emitter<AnalysisState> emit,
  ) {
    emit(state.copyWith(
      status: AnalysisStatus.failure,
      errorMessage: event.error,
    ));
  }

  static String _humanizeError(Object e) {
    final msg = e.toString();
    if (msg.contains('RealtimeSubscribeException') ||
        msg.contains('channelError') ||
        msg.contains('RealtimeCloseEvent')) {
      return 'Lost connection to the server. Please check your internet and tap Try Again.';
    }
    if (msg.contains('SocketException') || msg.contains('NetworkException')) {
      return 'No internet connection. Please check your network and tap Try Again.';
    }
    return 'Could not load wound data. Please tap Try Again.';
  }

  @override
  Future<void> close() {
    _woundSubscription?.cancel();
    return super.close();
  }
}

class _AnalysisWoundsUpdated extends AnalysisEvent {
  final List<WoundImageModel> wounds;

  const _AnalysisWoundsUpdated(this.wounds);

  @override
  List<Object> get props => [wounds];
}

class _AnalysisErrorOccurred extends AnalysisEvent {
  final String error;

  const _AnalysisErrorOccurred(this.error);

  @override
  List<Object> get props => [error];
}

