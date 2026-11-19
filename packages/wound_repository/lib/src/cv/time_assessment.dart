// Seven-field T.I.M.E. assessment draft and mobile pre-check.
//
// Field names, vocabularies and rules mirror the V6 rule engine
// (rag-for-beginners: V6-GEN-C1 Phase 0 foundation/rule_engine.py,
// GEN-C1-FOUNDATION-20261117-v1-notes1). The backend validator stays
// authoritative; this pre-check only stops an obviously invalid submission.
//
// - CV output is a suggestion: every model-filled field must be confirmed or
//   edited by the user before the draft is ready.
// - Notes are typed by the patient. CV never fills them.
// - Nothing is rescaled, rounded or defaulted. Missing stays missing.

import 'cv_analysis.dart';

/// V6 field names, in V6 order.
const List<String> kTimeFields = [
  'necrotic_pct',
  'slough_pct',
  'granulation_pct',
  'infection',
  'moisture',
  'edge',
  'notes',
];

/// V6 categorical vocabularies (exact strings).
const Map<String, List<String>> kTimeLabels = {
  'infection': ['Not infected', 'Locally infected'],
  'moisture': ['Low', 'Moderate', 'High'],
  'edge': ['Advancing', 'Non-advancing', 'Rolled/undermined'],
};

/// V6 tissue-total tolerance (exact comparison, not rounding).
const double kTissueTotalTolerance = 1e-8;

/// V6 maximum Notes length.
const int kNotesMaxLength = 8000;

/// Where a field's current value came from.
enum FieldSource {
  /// No value yet.
  empty,

  /// Filled from CV; not yet confirmed by the user.
  modelPrediction,

  /// User accepted the model value unchanged.
  modelConfirmed,

  /// User typed or picked the value without a model value.
  manualEntry,

  /// User replaced a model value.
  manualCorrection,
}

/// One field of the draft.
class TimeField<T> {
  final T? value;
  final FieldSource source;

  /// The model's original value, kept for provenance after an edit.
  final T? modelValue;

  const TimeField({this.value, this.source = FieldSource.empty, this.modelValue});

  bool get needsConfirmation => source == FieldSource.modelPrediction;
}

/// Seven-field draft. Immutable; edits return a new draft.
class TimeAssessmentDraft {
  final Map<String, TimeField<Object>> fields;

  /// CV request this draft was prefilled from, if any.
  final String? cvRequestId;

  const TimeAssessmentDraft._(this.fields, this.cvRequestId);

  /// All seven fields empty.
  factory TimeAssessmentDraft.empty() =>
      TimeAssessmentDraft._({for (final f in kTimeFields) f: const TimeField<Object>()}, null);

  /// Prefills from a CV result. Fills a field only when the stage is `ok` and
  /// the value is present and valid. Tissue is all-or-nothing. Notes stay
  /// empty.
  factory TimeAssessmentDraft.fromCv(CvAnalysisResult cv) {
    final f = {for (final k in kTimeFields) k: const TimeField<Object>()};
    TimeField<Object> predicted(Object v) =>
        TimeField<Object>(value: v, source: FieldSource.modelPrediction, modelValue: v);

    final t = cv.tissue;
    if (t != null && t.status == CvStageStatus.ok && t.isComplete) {
      f['necrotic_pct'] = predicted(t.necroticPct!);
      f['slough_pct'] = predicted(t.sloughPct!);
      f['granulation_pct'] = predicted(t.granulationPct!);
    }

    final ime = cv.ime;
    if (ime != null && ime.status == CvStageStatus.ok) {
      for (final (key, axis) in [('infection', ime.infection), ('moisture', ime.moisture), ('edge', ime.edge)]) {
        final label = axis?.v6Label;
        // An unknown label is not "normalised"; the field stays empty.
        if (label != null && kTimeLabels[key]!.contains(label)) f[key] = predicted(label);
      }
    }
    return TimeAssessmentDraft._(f, cv.requestId);
  }

  TimeField<Object> operator [](String key) => fields[key]!;

  /// User accepts the current model value of [key] unchanged.
  TimeAssessmentDraft confirm(String key) {
    final cur = this[key];
    if (cur.source != FieldSource.modelPrediction) return this;
    return _with(key, TimeField<Object>(value: cur.value, source: FieldSource.modelConfirmed, modelValue: cur.modelValue));
  }

  /// User sets [key] to [value] (null clears it).
  TimeAssessmentDraft edit(String key, Object? value) {
    if (!fields.containsKey(key)) throw ArgumentError.value(key, 'key', 'Not a T.I.M.E. field');
    final cur = this[key];
    final FieldSource source;
    if (value == null) {
      source = FieldSource.empty;
    } else if (cur.modelValue != null) {
      source = value == cur.modelValue ? FieldSource.modelConfirmed : FieldSource.manualCorrection;
    } else {
      source = FieldSource.manualEntry;
    }
    return _with(key, TimeField<Object>(value: value, source: source, modelValue: cur.modelValue));
  }

  TimeAssessmentDraft _with(String key, TimeField<Object> field) =>
      TimeAssessmentDraft._({...fields, key: field}, cvRequestId);

  /// Values as the V6 request body (only after [validate] reports ready).
  Map<String, Object?> toV6Json() => {for (final k in kTimeFields) k: this[k].value};

  /// Mobile pre-check, mirroring rule_engine._validate (full mode).
  TimeValidation validate() {
    final missing = <String>[], errors = <String>[], unconfirmed = <String>[];
    final numbers = <String, double>{};
    for (final key in kTimeFields) {
      final field = this[key];
      final v = field.value;
      if (v == null) {
        missing.add(key);
        continue;
      }
      if (field.needsConfirmation) unconfirmed.add(key);
      if (key.endsWith('_pct')) {
        if (v is! num) {
          errors.add('$key:INVALID_NUMBER_TYPE');
        } else if (!v.isFinite || v < 0 || v > 100) {
          errors.add('$key:NONFINITE_OR_RANGE');
        } else {
          numbers[key] = v.toDouble();
        }
      } else if (kTimeLabels.containsKey(key)) {
        if (v is! String || !kTimeLabels[key]!.contains(v)) errors.add('$key:UNRECOGNIZED_LABEL');
      } else if (v is! String || v.length > kNotesMaxLength) {
        errors.add('notes:INVALID_TEXT');
      }
    }
    final n = numbers['necrotic_pct'], s = numbers['slough_pct'], g = numbers['granulation_pct'];
    if (n != null && s != null && n + s > 100) errors.add('NONVIABLE_TOTAL_EXCEEDS_100');
    if (n != null && s != null && g != null && ((n + s + g) - 100).abs() > kTissueTotalTolerance) {
      errors.add('TISSUE_TOTAL_NOT_100_WITHIN_1E-8');
    }
    return TimeValidation(missing: missing, errors: errors, unconfirmed: unconfirmed);
  }
}

/// Outcome of [TimeAssessmentDraft.validate].
class TimeValidation {
  final List<String> missing, errors, unconfirmed;
  const TimeValidation({required this.missing, required this.errors, required this.unconfirmed});

  /// Complete, valid and every model value confirmed or edited by the user.
  bool get isReady => missing.isEmpty && errors.isEmpty && unconfirmed.isEmpty;
}
