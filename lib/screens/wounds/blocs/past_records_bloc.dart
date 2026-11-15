import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

part 'past_records_event.dart';
part 'past_records_state.dart';

class PastRecordsBloc extends Bloc<PastRecordsEvent, PastRecordsState> {
  final WoundRepository _woundRepository;
  StreamSubscription<List<WoundImageModel>>? _woundSubscription;

  PastRecordsBloc({required WoundRepository woundRepository})
      : _woundRepository = woundRepository,
        super(const PastRecordsState.initial()) {
    on<PastRecordsStarted>(_onStarted);
    on<_PastRecordsWoundsUpdated>(_onWoundsUpdated);
    // Keeps any loaded list (copyWith), so a failed refresh doesn't clear it.
    on<_PastRecordsFailed>(
      (event, emit) => emit(state.copyWith(
        status: PastRecordsStatus.failure,
        errorMessage: event.message,
      )),
    );
  }

  /// Also the refresh / retry event. copyWith keeps a loaded list, so a
  /// reload shows the list (not the loading view) until new data arrives.
  Future<void> _onStarted(PastRecordsStarted event, Emitter<PastRecordsState> emit) async {
    emit(state.copyWith(status: PastRecordsStatus.loading));

    try {
      // Cancel old subscription if any
      await _woundSubscription?.cancel();

      // Listen to the wounds stream
      _woundSubscription = _woundRepository.getWounds().listen(
        (wounds) {
          add(_PastRecordsWoundsUpdated(wounds));
        },
        // Through an event: emit can't be called after this handler returns.
        onError: (Object error) => add(_PastRecordsFailed(error.toString())),
      );
    } catch (e) {
      emit(state.copyWith(
        status: PastRecordsStatus.failure,
        errorMessage: e.toString(),
      ));
    }
  }

  void _onWoundsUpdated(
    _PastRecordsWoundsUpdated event,
    Emitter<PastRecordsState> emit,
  ) {
    // Sort wounds by createdAt in descending order
    final sortedWounds = List<WoundImageModel>.from(event.wounds)
      ..sort((a, b) {
        if (a.createdAt == null && b.createdAt == null) return 0;
        if (a.createdAt == null) return 1;
        if (b.createdAt == null) return -1;
        return b.createdAt!.compareTo(a.createdAt!);
      });

    emit(state.copyWith(
      status: PastRecordsStatus.success,
      wounds: sortedWounds,
      sites: groupWoundSites(sortedWounds),
    ));
  }

  @override
  Future<void> close() {
    _woundSubscription?.cancel();
    return super.close();
  }
}

