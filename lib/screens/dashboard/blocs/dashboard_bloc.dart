import 'dart:async';
import 'dart:developer';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/measurement/measurement.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

part 'dashboard_event.dart';
part 'dashboard_state.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final WoundRepository _woundRepository;
  StreamSubscription<List<WoundImageModel>>? _woundSubscription;
  StreamSubscription<List<DoctorNote>>? _notesSubscription;

  /// Bumped by [DashboardCleared] (sign-out). A (re)subscribe that started
  /// before the clear sees a different value after its awaits and stops, so
  /// no stream of the previous account is left running.
  int _session = 0;

  DashboardBloc({required WoundRepository woundRepository})
      : _woundRepository = woundRepository,
        super(const DashboardState()) {
    on<DashboardStarted>(_onStarted);
    on<DashboardRefreshRequested>(_onRefresh);
    on<DashboardCleared>(_onCleared);
    on<DashboardWoundTypeSelected>(_onWoundTypeSelected);
    on<_DashboardWoundsUpdated>(_onWoundsUpdated);
    on<_DashboardFailed>(_onFailed);
    on<DashboardCheckLayersRequested>(_onCheckLayersRequested);
    on<_DashboardNotesUpdated>(_onNotesUpdated);
  }

  /// Signs one shown check's outline and tissue map (one request). A missing
  /// file, or a failed request, leaves that view unavailable, as before.
  Future<void> _onCheckLayersRequested(DashboardCheckLayersRequested event, Emitter<DashboardState> emit) async {
    final name = event.check.originalImageName;
    if (state.checkLayers.containsKey(name)) return;
    emit(_withLayers({...state.checkLayers, name: const CheckLayers.loading()}));
    CheckLayers layers;
    try {
      final signed = await _woundRepository.signLayers([event.check], const {WoundLayer.outline, WoundLayer.tissueMap});
      final c = signed.isEmpty ? null : signed.first;
      layers = CheckLayers(outlineUrl: c?.overlayUrl, tissueMapUrl: c?.tissueUrl);
    } catch (_) {
      layers = const CheckLayers();
    }
    emit(_withLayers({...state.checkLayers, name: layers}));
  }

  DashboardState _withLayers(Map<String, CheckLayers> layers) => DashboardState(
        status: state.status,
        allWounds: state.allWounds,
        filteredWounds: state.filteredWounds,
        woundTypes: state.woundTypes,
        selectedWoundType: state.selectedWoundType,
        errorMessage: state.errorMessage,
        checkLayers: layers,
        notesByCheckId: state.notesByCheckId,
      );

  Future<void> _onStarted(
    DashboardStarted event,
    Emitter<DashboardState> emit,
  ) async {
    // Once per sign-in: a repeat start keeps the running subscription
    // (DashboardCleared on sign-out resets it; refresh has its own event).
    if (_woundSubscription != null) return;
    emit(const DashboardState(status: DashboardStatus.loading));
    await _subscribe(emit);
  }

  /// Reloads like [DashboardStarted] but keeps the selected site, so a
  /// refresh (pull-to-refresh, or after an upload) doesn't jump to another
  /// wound.
  Future<void> _onRefresh(
    DashboardRefreshRequested event,
    Emitter<DashboardState> emit,
  ) async {
    // Keeps the loaded wounds, so Progress shows its list (not a loading
    // view) while it reloads (decision AN).
    emit(_withStatus(DashboardStatus.loading));
    await _subscribe(emit);
  }

  /// The current data with a new [status] (and [errorMessage]).
  DashboardState _withStatus(DashboardStatus status, {String? errorMessage}) => DashboardState(
        status: status,
        allWounds: state.allWounds,
        filteredWounds: state.filteredWounds,
        woundTypes: state.woundTypes,
        selectedWoundType: state.selectedWoundType,
        errorMessage: errorMessage,
        checkLayers: state.checkLayers,
        notesByCheckId: state.notesByCheckId,
      );

  Future<void> _subscribe(Emitter<DashboardState> emit) async {
    final session = _session;
    try {
      await _woundSubscription?.cancel();
      if (session != _session) return; // signed out meanwhile
      _woundSubscription = _woundRepository.getWounds().listen(
        (wounds) => add(_DashboardWoundsUpdated(wounds)),
        onError: (Object e) => add(_DashboardFailed(_humanizeError(e))),
      );
    } catch (e) {
      // Keeps any loaded wounds and notes (decision AN).
      emit(_withStatus(DashboardStatus.failure, errorMessage: _humanizeError(e)));
    }
    await _subscribeNotes(session);
  }

  /// Doctors' notes, alongside the wounds. A failure only logs and never
  /// blocks the wounds: before any notes load every check reads "Awaiting
  /// review"; notes already loaded stay until the next refresh or sign-in
  /// (pull to refresh resubscribes).
  Future<void> _subscribeNotes(int session) async {
    try {
      await _notesSubscription?.cancel();
      if (session != _session) return; // signed out meanwhile
      _notesSubscription = _woundRepository.watchDoctorNotes().listen(
        (notes) => add(_DashboardNotesUpdated(notes)),
        onError: (Object e, StackTrace st) => log('Doctor notes failed: $e', stackTrace: st),
      );
    } catch (e, st) {
      _notesSubscription = null;
      log('Doctor notes failed: $e', stackTrace: st);
    }
  }

  void _onNotesUpdated(_DashboardNotesUpdated event, Emitter<DashboardState> emit) {
    emit(DashboardState(
      status: state.status,
      allWounds: state.allWounds,
      filteredWounds: state.filteredWounds,
      woundTypes: state.woundTypes,
      selectedWoundType: state.selectedWoundType,
      errorMessage: state.errorMessage,
      checkLayers: state.checkLayers,
      notesByCheckId: {for (final n in event.notes) n.woundId: n},
    ));
  }

  /// A failed (re)load keeps any loaded wounds (decision AN).
  void _onFailed(_DashboardFailed event, Emitter<DashboardState> emit) {
    emit(_withStatus(DashboardStatus.failure, errorMessage: event.message));
  }

  Future<void> _onCleared(
    DashboardCleared event,
    Emitter<DashboardState> emit,
  ) async {
    // Reset first, then cancel: until then the next account's start must
    // not see a subscription, and nothing of this account may show.
    _session++;
    final old = _woundSubscription;
    final oldNotes = _notesSubscription;
    _woundSubscription = null;
    _notesSubscription = null;
    emit(const DashboardState());
    await old?.cancel();
    await oldNotes?.cancel();
  }

  void _onWoundTypeSelected(
    DashboardWoundTypeSelected event,
    Emitter<DashboardState> emit,
  ) {
    emit(DashboardState(
      status: state.status,
      allWounds: state.allWounds,
      woundTypes: state.woundTypes,
      selectedWoundType: event.woundType,
      filteredWounds: _filterAndSort(state.allWounds, event.woundType),
      checkLayers: state.checkLayers,
      notesByCheckId: state.notesByCheckId,
    ));
  }

  void _onWoundsUpdated(
    _DashboardWoundsUpdated event,
    Emitter<DashboardState> emit,
  ) {
    final wounds = event.wounds;

    final woundTypesSet = <String>{};
    for (final w in wounds) {
      woundTypesSet.add(woundSiteOf(w));
    }
    final woundTypes = woundTypesSet.toList()..sort();

    String? selectedType = state.selectedWoundType;
    if (selectedType != null && !woundTypes.contains(selectedType)) {
      selectedType = woundTypes.isNotEmpty ? woundTypes.first : null;
    }
    if (selectedType == null && woundTypes.isNotEmpty) {
      selectedType = woundTypes.first;
    }

    emit(DashboardState(
      status: DashboardStatus.success,
      allWounds: wounds,
      filteredWounds: _filterAndSort(wounds, selectedType),
      woundTypes: woundTypes,
      selectedWoundType: selectedType,
      notesByCheckId: state.notesByCheckId,
    ));
  }

  List<WoundImageModel> _filterAndSort(
    List<WoundImageModel> wounds,
    String? woundType,
  ) {
    final filtered = woundType == null
        ? List<WoundImageModel>.from(wounds)
        : wounds
            .where((w) => woundSiteOf(w) == woundType)
            .toList();

    filtered.sort((a, b) {
      if (a.createdAt == null) return -1;
      if (b.createdAt == null) return 1;
      return a.createdAt!.compareTo(b.createdAt!);
    });

    return filtered;
  }

  static String _humanizeError(Object e) {
    final msg = e.toString();
    if (msg.contains('RealtimeSubscribeException') ||
        msg.contains('channelError') ||
        msg.contains('RealtimeCloseEvent')) {
      return 'Lost connection to the server. Please check your internet and try again.';
    }
    if (msg.contains('SocketException') || msg.contains('NetworkException')) {
      return 'No internet connection. Please check your network and try again.';
    }
    return 'Could not load dashboard data. Please try again.';
  }

  @override
  Future<void> close() {
    _woundSubscription?.cancel();
    _notesSubscription?.cancel();
    return super.close();
  }
}

class _DashboardWoundsUpdated extends DashboardEvent {
  final List<WoundImageModel> wounds;
  const _DashboardWoundsUpdated(this.wounds);

  @override
  List<Object?> get props => [wounds];
}

class _DashboardFailed extends DashboardEvent {
  const _DashboardFailed(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

class _DashboardNotesUpdated extends DashboardEvent {
  const _DashboardNotesUpdated(this.notes);
  final List<DoctorNote> notes;

  @override
  List<Object?> get props => [notes];
}
