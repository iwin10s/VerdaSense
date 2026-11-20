import 'dart:developer';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:wound_repository/wound_repository.dart';

enum TimeAssessmentStatus {
  loading,

  /// [TimeAssessmentState.record] holds the stored assessment.
  loaded,

  /// The check was saved without an assessment.
  none,
  error,
}

class TimeAssessmentState extends Equatable {
  const TimeAssessmentState({this.status = TimeAssessmentStatus.loading, this.record});

  final TimeAssessmentStatus status;
  final TimeAssessmentRecord? record;

  @override
  List<Object?> get props => [status, record?.id];
}

/// The saved T.I.M.E. assessment of one check, read from the repository
/// (public.time_assessments). One per card; created for each check shown.
class TimeAssessmentCubit extends Cubit<TimeAssessmentState> {
  TimeAssessmentCubit({required WoundRepository woundRepository, required this.woundId})
    : _repository = woundRepository,
      super(const TimeAssessmentState());

  final WoundRepository _repository;

  /// `wounds.id` of the check.
  final String woundId;

  /// Reads the assessment; also "Try again" after an error.
  Future<void> load() async {
    emit(const TimeAssessmentState());
    try {
      final record = await _repository.getTimeAssessment(woundId);
      if (isClosed) return;
      emit(
        TimeAssessmentState(
          status: record == null ? TimeAssessmentStatus.none : TimeAssessmentStatus.loaded,
          record: record,
        ),
      );
    } catch (e) {
      log('TimeAssessmentCubit: loading the assessment failed: $e');
      if (!isClosed) emit(const TimeAssessmentState(status: TimeAssessmentStatus.error));
    }
  }
}
