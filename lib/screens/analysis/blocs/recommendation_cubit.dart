import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:wound_repository/wound_repository.dart';

class RecommendationState extends Equatable {
  const RecommendationState({this.stages = const [], this.result, this.errorKind, this.running = false});

  /// The backend's stage events so far, in order (the screen words them).
  final List<RecommendationEvent> stages;

  /// The validated result. Kept while a regeneration runs.
  final RecommendationResult? result;

  /// Why the request failed; null when it didn't.
  final EvidenceErrorKind? errorKind;
  final bool running;

  @override
  List<Object?> get props => [stages, result, errorKind, running];
}

/// Dressing recommendation for one saved check (verdasense.recommendation.v1)
/// over server-sent events. One request when created; "Try again" is a new
/// request; [start] with `regenerate: true` is the only way to ask for a new
/// generation. Closing cancels the stream (the backend still finishes and
/// saves).
class RecommendationCubit extends Cubit<RecommendationState> {
  RecommendationCubit({required RecommendationClient client, required this.woundId})
    : _client = client,
      super(const RecommendationState());

  final RecommendationClient _client;
  final String woundId;
  StreamSubscription<RecommendationEvent>? _sub;

  void start({bool regenerate = false}) {
    _sub?.cancel();
    emit(RecommendationState(running: true, result: regenerate ? state.result : null));
    _sub = _client
        .recommendStream(woundId, regenerate: regenerate)
        .listen(
          (e) {
            if (isClosed) return;
            final result = e.result;
            if (result != null) {
              emit(RecommendationState(stages: state.stages, result: result));
            } else {
              emit(RecommendationState(stages: [...state.stages, e], result: state.result, running: true));
            }
          },
          onError: (Object e) {
            if (isClosed) return;
            emit(
              RecommendationState(
                stages: state.stages,
                result: state.result,
                errorKind: e is EvidenceException ? e.kind : EvidenceErrorKind.badResponse,
              ),
            );
          },
          onDone: () {
            if (!isClosed && state.running) {
              emit(RecommendationState(stages: state.stages, result: state.result, errorKind: state.errorKind));
            }
          },
          cancelOnError: true,
        );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
