import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:wound_repository/wound_repository.dart';

enum EvidenceStatus { loading, loaded, error }

class EvidenceState extends Equatable {
  const EvidenceState({this.status = EvidenceStatus.loading, this.result, this.errorKind});

  final EvidenceStatus status;
  final EvidenceResult? result;

  /// Why the request failed (status error); the screen maps it to copy.
  final EvidenceErrorKind? errorKind;

  @override
  List<Object?> get props => [status, result?.requestId, errorKind];
}

/// Supporting evidence for one saved check (verdasense.retrieval.v1). One
/// request when created; [load] again only for "Try again" after an error.
class EvidenceCubit extends Cubit<EvidenceState> {
  EvidenceCubit({required EvidenceClient client, required this.woundId})
    : _client = client,
      super(const EvidenceState());

  final EvidenceClient _client;
  final String woundId;
  bool _inFlight = false;

  Future<void> load() async {
    if (_inFlight) return;
    _inFlight = true;
    emit(const EvidenceState());
    try {
      final result = await _client.retrieve(woundId);
      if (!isClosed) emit(EvidenceState(status: EvidenceStatus.loaded, result: result));
    } catch (e) {
      if (!isClosed) {
        emit(
          EvidenceState(
            status: EvidenceStatus.error,
            errorKind: e is EvidenceException ? e.kind : EvidenceErrorKind.badResponse,
          ),
        );
      }
    } finally {
      _inFlight = false;
    }
  }
}
