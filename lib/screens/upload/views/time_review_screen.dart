import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Review the seven T.I.M.E. fields after the unified CV analysis
/// (verdasense.cv.v1), before the check is saved.
///
/// AI values arrive as suggestions (TimeAssessmentDraft.fromCv): each must be
/// confirmed or changed; nothing is confirmed by opening the screen. Missing
/// values stay empty (never 0) and are entered by hand. Notes are typed by the
/// user only. Saving is enabled when the draft passes the V6 pre-check.
class TimeReviewScreen extends StatefulWidget {
  const TimeReviewScreen({super.key});

  static const String routeName = 'upload-time-review';

  static Future<void> open(BuildContext context, UploadBloc bloc) => Navigator.of(context).push(MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => BlocProvider.value(value: bloc, child: const TimeReviewScreen()),
      ));

  static const String title = 'Review assessment';
  static const String intro =
      'These are AI suggestions. Check each one, then confirm it or change it. You can save once every value is set.';
  static const String partialNote = "Some results weren't available. Enter the missing values yourself.";
  static const String tissueHeading = 'Tissue in the wound (%)';
  static const String tissueNote = 'Estimated from colour inside the outline. The three values must add up to 100.';
  static const String confirmLabel = 'Confirm';
  static const String notesLabel = 'Notes (optional)';
  static const String notesHint = 'Anything you noticed, e.g. pain, smell or more fluid';
  static const String saveLabel = 'Save check';
  static const String edgeNote = "The AI can't detect rolled or undermined edges. Choose it if you see it.";
  static const String savingFailed = "Your check couldn't be saved. Try again.";
  static const String assessmentNotSaved =
      "Your check was saved, but the assessment wasn't. Tap Save check to try again.";

  static const Map<String, String> fieldLabels = {
    'necrotic_pct': 'Necrotic (black)',
    'slough_pct': 'Slough (yellow)',
    'granulation_pct': 'Granulation (red)',
    'infection': 'Infection',
    'moisture': 'Moisture',
    'edge': 'Wound edge',
  };

  static Key pctKey(String field) => ValueKey('time-pct-$field');
  static Key confirmKey(String field) => ValueKey('time-confirm-$field');
  static Key optionKey(String field, String label) => ValueKey('time-option-$field-$label');
  static const Key notesKey = ValueKey('time-notes');
  static const Key saveKey = ValueKey('time-save');

  @override
  State<TimeReviewScreen> createState() => _TimeReviewScreenState();
}

const _pctFields = ['necrotic_pct', 'slough_pct', 'granulation_pct'];
const _labelFields = ['infection', 'moisture', 'edge'];

class _TimeReviewScreenState extends State<TimeReviewScreen> {
  late final UploadBloc _bloc = context.read<UploadBloc>();
  late TimeAssessmentDraft _draft;
  late final Map<String, TextEditingController> _pct;
  final _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    final r = _bloc.state.cvResult;
    // Notes start empty (allowed by V6); CV never fills them.
    _draft = (r == null ? TimeAssessmentDraft.empty() : TimeAssessmentDraft.fromCv(r)).edit('notes', '');
    _pct = {for (final f in _pctFields) f: TextEditingController(text: _fmt(_draft[f].value))};
  }

  @override
  void dispose() {
    for (final c in _pct.values) {
      c.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  static String _fmt(Object? v) {
    if (v is! num) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  void _setPct(String field, String text) {
    final t = text.trim();
    // Text that isn't a number is kept as text, so the check reports it.
    final Object? value = t.isEmpty ? null : (double.tryParse(t) ?? t);
    setState(() => _draft = _draft.edit(field, value));
  }

  void _confirm(String field) => setState(() => _draft = _draft.confirm(field));

  @override
  Widget build(BuildContext context) {
    final r = _bloc.state.cvResult;
    final inference = _bloc.state.pendingInference;
    final validation = _draft.validate();
    return BlocConsumer<UploadBloc, UploadState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        final message = state.status != UploadStatus.error
            ? null
            : switch (state.failure) {
                UploadFailure.savingFailed => TimeReviewScreen.savingFailed,
                UploadFailure.assessmentNotSaved => TimeReviewScreen.assessmentNotSaved,
                _ => null,
              };
        if (message != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, state) {
        final saving = state.status == UploadStatus.saving || state.status == UploadStatus.success;
        return PopScope(
          canPop: !saving,
          child: Scaffold(
            appBar: const AppTopBar.detail(title: TimeReviewScreen.title),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.pageMargin, AppSpacing.sm, AppSpacing.pageMargin, AppSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!validation.isReady) ...[
                      Text(_remaining(validation),
                          textAlign: TextAlign.center, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    AppButton(
                      key: TimeReviewScreen.saveKey,
                      label: TimeReviewScreen.saveLabel,
                      isLoading: saving,
                      onPressed: validation.isReady && !saving
                          ? () => _bloc.add(UploadAssessmentConfirmed(_draft))
                          : null,
                    ),
                  ],
                ),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              children: [
                if (inference != null)
                  Row(children: [
                    Expanded(
                      child: WoundImageFrame(
                        image: MemoryImage(inference.overlayBytes),
                        semanticLabel: 'Wound outline',
                        cornerLabel: 'Outline',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: WoundImageFrame(
                        image: MemoryImage(inference.tissueBytes),
                        semanticLabel: 'Tissue map',
                        cornerLabel: 'Tissue',
                      ),
                    ),
                  ]),
                const SizedBox(height: AppSpacing.md),
                const InfoBanner(message: TimeReviewScreen.intro),
                if (r != null && r.status != CvOverallStatus.complete) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const InfoBanner(tone: InfoBannerTone.warning, message: TimeReviewScreen.partialNote),
                ],
                const SizedBox(height: AppSpacing.lg),
                const SectionHeader(title: TimeReviewScreen.tissueHeading),
                Text(TimeReviewScreen.tissueNote, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: AppSpacing.sm),
                for (final f in _pctFields) _pctRow(f, validation),
                _tissueTotal(validation),
                const SizedBox(height: AppSpacing.lg),
                for (final f in _labelFields) _labelRow(f, r),
                const SizedBox(height: AppSpacing.md),
                Text(TimeReviewScreen.notesLabel, style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  key: TimeReviewScreen.notesKey,
                  controller: _notes,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: kNotesMaxLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: TimeReviewScreen.notesHint, border: OutlineInputBorder()),
                  onChanged: (t) => setState(() => _draft = _draft.edit('notes', t)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _remaining(TimeValidation v) {
    final parts = <String>[
      if (v.unconfirmed.isNotEmpty) '${v.unconfirmed.length} AI value${v.unconfirmed.length == 1 ? '' : 's'} to confirm',
      if (v.missing.isNotEmpty) '${v.missing.length} value${v.missing.length == 1 ? '' : 's'} to enter',
      if (v.errors.isNotEmpty) 'some values to fix',
    ];
    return 'Still needed: ${parts.join(', ')}.';
  }

  Widget _status(String field) {
    final f = _draft[field];
    final (label, icon, tone) = switch (f.source) {
      FieldSource.modelPrediction => ('AI suggestion', Icons.auto_awesome_outlined, StatusTone.warning),
      FieldSource.modelConfirmed => ('Confirmed', Icons.check_circle_outline, StatusTone.success),
      FieldSource.manualCorrection => ('Changed by you', Icons.edit_outlined, StatusTone.primary),
      FieldSource.manualEntry => ('Entered by you', Icons.edit_outlined, StatusTone.neutral),
      FieldSource.empty => ('Not available, enter it', Icons.help_outline, StatusTone.neutral),
    };
    return StatusChip(label: label, icon: icon, tone: tone, size: ChipSize.sm);
  }

  Widget _confirmButton(String field) => _draft[field].needsConfirmation
      ? TextButton(
          key: TimeReviewScreen.confirmKey(field),
          onPressed: () => _confirm(field),
          child: const Text(TimeReviewScreen.confirmLabel),
        )
      : const SizedBox.shrink();

  /// Status chip and, for an unconfirmed AI value, its Confirm button. Wraps
  /// on narrow phones instead of overflowing.
  Widget _statusLine(String field) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        children: [_status(field), _confirmButton(field)],
      );

  Widget _pctRow(String field, TimeValidation v) {
    final err = v.errors.where((e) => e.startsWith('$field:')).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
              key: TimeReviewScreen.pctKey(field),
              controller: _pct[field]!,
              label: TimeReviewScreen.fieldLabels[field]!,
              hint: 'Not available',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              suffix: const Text('%'),
              errorText: err == null ? null : (err.endsWith('INVALID_NUMBER_TYPE') ? 'Enter a number' : 'Use 0 to 100'),
              onChanged: (t) => _setPct(field, t),
          ),
          _statusLine(field),
        ],
      ),
    );
  }

  Widget _tissueTotal(TimeValidation v) {
    final values = [for (final f in _pctFields) _draft[f].value];
    if (values.any((x) => x is! num)) return const SizedBox.shrink();
    final total = values.fold<double>(0, (a, x) => a + (x as num).toDouble());
    final off = v.errors.contains('TISSUE_TOTAL_NOT_100_WITHIN_1E-8') || v.errors.contains('NONVIABLE_TOTAL_EXCEEDS_100');
    final shown = total.toStringAsFixed(total == total.roundToDouble() ? 0 : 1);
    return Text(
      off ? 'Total $shown%. Adjust the values so they add up to 100%.' : 'Total $shown%',
      style: AppTypography.bodySm.copyWith(color: off ? AppColors.danger : AppColors.textSecondary),
    );
  }

  Widget _labelRow(String field, CvAnalysisResult? r) {
    final axis = switch (field) {
      'infection' => r?.ime?.infection,
      'moisture' => r?.ime?.moisture,
      _ => r?.ime?.edge,
    };
    final current = _draft[field].value;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(TimeReviewScreen.fieldLabels[field]!, style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
          _statusLine(field),
          const SizedBox(height: AppSpacing.xs),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            for (final option in kTimeLabels[field]!)
              SelectChip(
                key: TimeReviewScreen.optionKey(field, option),
                label: option,
                selected: current == option,
                onTap: () => setState(() => _draft = _draft.edit(field, option)),
              ),
          ]),
          if (axis?.rawLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('AI said: ${axis!.rawLabel}${axis.v6Label == null ? ' (no matching option)' : ''}',
                style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          ],
          if (field == 'edge') ...[
            const SizedBox(height: AppSpacing.xs),
            Text(TimeReviewScreen.edgeNote, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          ],
        ],
      ),
    );
  }
}
