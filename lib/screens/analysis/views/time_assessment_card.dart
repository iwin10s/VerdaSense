import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/time_assessment_cubit.dart';
import 'package:verdasense/screens/analysis/views/evidence_screen.dart';
import 'package:verdasense/screens/analysis/views/recommendation_screen.dart';
import 'package:verdasense/screens/shared/optional_provider.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// The saved T.I.M.E. assessment of one check, read from Supabase
/// (public.time_assessments), never from the upload flow's memory.
///
/// Shows nothing while loading and for checks saved without one (older
/// checks, or a save whose assessment failed), so history isn't filled with
/// empty cards; nothing is invented for them. A load error shows the card
/// with "Try again".
class TimeAssessmentCard extends StatelessWidget {
  const TimeAssessmentCard({super.key, required this.woundId});

  /// `wounds.id` of the check.
  final String woundId;

  static const String heading = 'T.I.M.E. assessment';
  static const String loadFailed = "Couldn't load the assessment";
  static const String retryLabel = 'Try again';
  static const String caption = 'Values you confirmed or entered when saving. AI suggestions are not a diagnosis.';
  static const String noNotes = 'No notes';

  static const Map<String, String> labels = {
    'necrotic_pct': 'Necrotic',
    'slough_pct': 'Slough',
    'granulation_pct': 'Granulation',
    'infection': 'Infection',
    'moisture': 'Moisture',
    'edge': 'Wound edge',
  };

  static const String evidenceLabel = 'View supporting evidence';
  static const Key evidenceKey = ValueKey('saved-time-evidence');
  static const String recommendationLabel = 'View dressing recommendation';
  static const Key recommendationKey = ValueKey('saved-time-recommendation');

  static Key valueKey(String field) => ValueKey('saved-time-$field');
  static Key sourceKey(String field) => ValueKey('saved-time-source-$field');

  /// Plain-language source of one value.
  static String sourceText(TimeFieldProvenance p, String field) {
    String shown(Object? v) => v is num ? '${_pct(v)}%' : '$v';
    return switch (p.source) {
      'model_confirmed' => 'AI, confirmed by you',
      'manual_correction' => 'Changed by you (AI suggested ${shown(p.modelValue)})',
      _ => 'Entered by you',
    };
  }

  static String _pct(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(woundId), // a different check gets its own cubit
      create: (ctx) => TimeAssessmentCubit(woundRepository: ctx.read<WoundRepository>(), woundId: woundId)..load(),
      child: _TimeAssessmentView(woundId: woundId),
    );
  }
}

class _TimeAssessmentView extends StatelessWidget {
  const _TimeAssessmentView({required this.woundId});

  final String woundId;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TimeAssessmentCubit, TimeAssessmentState>(
      builder: (context, state) {
        final Widget body;
        switch (state.status) {
          case TimeAssessmentStatus.loading:
          case TimeAssessmentStatus.none:
            return const SizedBox.shrink();
          case TimeAssessmentStatus.error:
            body = StateView(
              kind: StateViewKind.error,
              title: TimeAssessmentCard.loadFailed,
              message: 'Check your connection and try again.',
              actionLabel: TimeAssessmentCard.retryLabel,
              onAction: context.read<TimeAssessmentCubit>().load,
            );
          case TimeAssessmentStatus.loaded:
            body = _values(context, state.record!);
        }
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: TimeAssessmentCard.heading),
                const SizedBox(height: AppSpacing.sm),
                body,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _values(BuildContext context, TimeAssessmentRecord r) {
    final secondary = AppTypography.bodySm.copyWith(color: AppColors.textSecondary);
    Widget row(String field) {
      final v = r.valueOf(field);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(TimeAssessmentCard.labels[field]!,
                      style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    v is num ? '${TimeAssessmentCard._pct(v)}%' : '$v',
                    key: TimeAssessmentCard.valueKey(field),
                    textAlign: TextAlign.end,
                    style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading),
                  ),
                ),
              ],
            ),
            Text(TimeAssessmentCard.sourceText(r.provenance[field]!, field),
                key: TimeAssessmentCard.sourceKey(field), style: secondary),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final f in TimeAssessmentCard.labels.keys) row(f),
        const SizedBox(height: AppSpacing.sm),
        Text('Notes', style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          r.notes.isEmpty ? TimeAssessmentCard.noNotes : r.notes,
          key: TimeAssessmentCard.valueKey('notes'),
          style: r.notes.isEmpty ? secondary : AppTypography.bodyMd.copyWith(color: AppColors.textHeading),
        ),
        const SizedBox(height: AppSpacing.smd),
        Text(TimeAssessmentCard.caption, style: secondary),
        // Research preview (P3-A): only when the retrieval API is configured.
        if (readOptional<EvidenceClient>(context) != null) ...[
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: TimeAssessmentCard.evidenceKey,
            label: TimeAssessmentCard.evidenceLabel,
            variant: AppButtonVariant.tonal,
            onPressed: () => EvidenceScreen.open(context, woundId),
          ),
        ],
        if (readOptional<RecommendationClient>(context) != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            key: TimeAssessmentCard.recommendationKey,
            label: TimeAssessmentCard.recommendationLabel,
            variant: AppButtonVariant.tonal,
            onPressed: () => RecommendationScreen.open(context, woundId),
          ),
        ],
      ],
    );
  }
}
