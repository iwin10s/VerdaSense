part of 'analysis_bloc.dart';

abstract class AnalysisEvent extends Equatable {
  const AnalysisEvent();

  @override
  List<Object?> get props => [];
}

class AnalysisStarted extends AnalysisEvent {
  const AnalysisStarted();
}

class AnalysisRefreshRequested extends AnalysisEvent {
  const AnalysisRefreshRequested();
}

class AnalysisCleared extends AnalysisEvent {
  const AnalysisCleared();
}

/// Limits "latest" and "recent" to one wound site (a check's `woundType`,
/// or 'Default Wound'). `null` = every site, the previous behaviour.
class AnalysisSiteSelected extends AnalysisEvent {
  const AnalysisSiteSelected(this.woundType);

  final String? woundType;

  @override
  List<Object?> get props => [woundType];
}

