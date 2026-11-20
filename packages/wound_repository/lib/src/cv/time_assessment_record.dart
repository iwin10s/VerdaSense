// A confirmed seven-field T.I.M.E. assessment as stored in
// public.time_assessments (supabase/p2c_time_assessments.sql).
//
// - Built only from a draft that passes validate(): every model value was
//   confirmed or changed by the user.
// - The user's final values and the model's original values are stored
//   separately (per-field provenance), so a correction stays visible.
// - Model outputs are suggestions; nothing here is a clinical diagnosis.

import 'cv_analysis.dart';
import 'time_assessment.dart';

/// Stored provenance vocabulary (database check constraint).
const Map<FieldSource, String> kStoredSource = {
  FieldSource.modelConfirmed: 'model_confirmed',
  FieldSource.manualCorrection: 'manual_correction',
  FieldSource.manualEntry: 'manual_entry',
};

/// Where one stored value came from.
class TimeFieldProvenance {
  /// `model_confirmed`, `manual_correction` or `manual_entry`.
  final String source;

  /// The model's value before the user's decision (null for manual entry).
  final Object? modelValue;

  /// IME output label, verbatim (IME fields only).
  final String? rawLabel;

  /// IME temperature-scaled softmax maximum (IME fields only).
  final double? confidence;

  const TimeFieldProvenance({required this.source, this.modelValue, this.rawLabel, this.confidence});

  bool get fromModel => source != 'manual_entry';

  Map<String, Object?> toJson() => {
        'source': source,
        'model_value': modelValue,
        if (rawLabel != null) 'raw_label': rawLabel,
        if (confidence != null) 'confidence': confidence,
      };

  static TimeFieldProvenance? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final source = raw['source'];
    if (source is! String || !kStoredSource.containsValue(source)) return null;
    final conf = raw['confidence'];
    return TimeFieldProvenance(
      source: source,
      modelValue: raw['model_value'],
      rawLabel: raw['raw_label'] is String ? raw['raw_label'] as String : null,
      confidence: conf is num ? conf.toDouble() : null,
    );
  }
}

class TimeAssessmentRecordException implements Exception {
  final String message;
  const TimeAssessmentRecordException(this.message);
  @override
  String toString() => 'TimeAssessmentRecordException: $message';
}

/// One row of public.time_assessments.
class TimeAssessmentRecord {
  /// Row id; null until stored.
  final String? id;

  /// `wounds.id` of the check this assessment belongs to (as text).
  final String woundId;

  final double necroticPct, sloughPct, granulationPct;
  final String infection, moisture, edge, notes;

  /// Seven keys, one per field.
  final Map<String, TimeFieldProvenance> provenance;

  /// verdasense.cv.v1 analyze / detect request ids and the box origin.
  final String? cvRequestId, detectRequestId, boxOrigin;

  /// Non-clinical CV context: contract, models, mapping, scores.
  final Map<String, Object?> cvSummary;

  final DateTime? createdAt;

  const TimeAssessmentRecord({
    this.id,
    required this.woundId,
    required this.necroticPct,
    required this.sloughPct,
    required this.granulationPct,
    required this.infection,
    required this.moisture,
    required this.edge,
    required this.notes,
    required this.provenance,
    this.cvRequestId,
    this.detectRequestId,
    this.boxOrigin,
    this.cvSummary = const {},
    this.createdAt,
  });

  /// From a draft the user has completed. Throws when the draft isn't ready.
  factory TimeAssessmentRecord.fromDraft({
    required String woundId,
    required TimeAssessmentDraft draft,
    CvAnalysisResult? cv,
    String? boxOrigin,
    String? detectRequestId,
  }) {
    final check = draft.validate();
    if (!check.isReady) {
      throw TimeAssessmentRecordException(
          'Assessment is not ready (missing ${check.missing}, errors ${check.errors}, unconfirmed ${check.unconfirmed}).');
    }
    final ime = cv?.ime;
    final axes = {'infection': ime?.infection, 'moisture': ime?.moisture, 'edge': ime?.edge};
    final provenance = <String, TimeFieldProvenance>{};
    for (final key in kTimeFields) {
      final f = draft[key];
      final source = kStoredSource[f.source];
      if (source == null) throw TimeAssessmentRecordException('$key has no confirmed value.');
      final axis = axes[key];
      provenance[key] = TimeFieldProvenance(
        source: source,
        modelValue: f.modelValue,
        rawLabel: f.modelValue == null ? null : axis?.rawLabel,
        confidence: f.modelValue == null ? null : axis?.confidence,
      );
    }
    double pct(String k) => (draft[k].value as num).toDouble();
    return TimeAssessmentRecord(
      woundId: woundId,
      necroticPct: pct('necrotic_pct'),
      sloughPct: pct('slough_pct'),
      granulationPct: pct('granulation_pct'),
      infection: draft['infection'].value as String,
      moisture: draft['moisture'].value as String,
      edge: draft['edge'].value as String,
      notes: draft['notes'].value as String,
      provenance: provenance,
      cvRequestId: cv?.requestId ?? draft.cvRequestId,
      detectRequestId: detectRequestId,
      boxOrigin: boxOrigin,
      cvSummary: cv == null ? const {} : cvSummaryOf(cv),
    );
  }

  /// Context kept for traceability (no images, no personal data).
  static Map<String, Object?> cvSummaryOf(CvAnalysisResult cv) {
    final seg = cv.segmentation, tissue = cv.tissue, ime = cv.ime;
    String? mapping;
    for (final a in [ime?.infection, ime?.moisture, ime?.edge]) {
      mapping ??= a?.mappingId;
    }
    return {
      'contract_version': 'verdasense.cv.v1',
      'overall_status': cv.status.name,
      'models': [
        for (final m in cv.models)
          {'stage': m.stage, 'service': m.service, 'revision': m.revision, 'weights_sha256': m.weightsSha256},
      ],
      'segmentation': {
        'status': seg?.status.name,
        'mask_quality_score': seg?.maskQualityScore,
        'score_kind': seg?.scoreKind,
        'mask_accepted': seg?.maskAccepted,
      },
      'tissue': {
        'status': tissue?.status.name,
        'denominator': tissue?.denominator,
        'cluster_quality': tissue?.clusterQuality,
      },
      'ime': {
        'status': ime?.status.name,
        'mapping_id': mapping,
        'mapping_clinically_verified': false,
        'mask_source': ime?.maskSource,
      },
      if (cv.missing.isNotEmpty) 'missing': cv.missing,
      if (cv.warnings.isNotEmpty) 'warnings': cv.warnings,
    };
  }

  /// `wounds.id` in the JSON type of its column (bigint ids as numbers).
  static Object woundIdValue(String id) => int.tryParse(id) ?? id;

  /// Insert body. `user_id` is set by the repository; id/created_at by the
  /// database.
  Map<String, Object?> toInsertRow({required String userId}) => {
        'user_id': userId,
        'wound_id': woundIdValue(woundId),
        'necrotic_pct': necroticPct,
        'slough_pct': sloughPct,
        'granulation_pct': granulationPct,
        'infection': infection,
        'moisture': moisture,
        'edge': edge,
        'notes': notes,
        'field_provenance': {for (final e in provenance.entries) e.key: e.value.toJson()},
        'cv_request_id': cvRequestId,
        'detect_request_id': detectRequestId,
        'box_origin': boxOrigin,
        'cv_summary': cvSummary,
      };

  /// From a stored row. Throws on a row that doesn't have the stored shape.
  factory TimeAssessmentRecord.fromRow(Map<String, dynamic> row) {
    double pct(String k) {
      final v = row[k];
      if (v is! num) throw TimeAssessmentRecordException('$k missing');
      return v.toDouble();
    }

    String text(String k) {
      final v = row[k];
      if (v is! String) throw TimeAssessmentRecordException('$k missing');
      return v;
    }

    final rawProv = row['field_provenance'];
    final provenance = <String, TimeFieldProvenance>{};
    for (final key in kTimeFields) {
      final p = TimeFieldProvenance.tryParse(rawProv is Map ? rawProv[key] : null);
      if (p == null) throw TimeAssessmentRecordException('provenance for $key missing');
      provenance[key] = p;
    }
    final summary = row['cv_summary'];
    final created = row['created_at'];
    return TimeAssessmentRecord(
      id: row['id']?.toString(),
      woundId: _idText(row['wound_id']),
      necroticPct: pct('necrotic_pct'),
      sloughPct: pct('slough_pct'),
      granulationPct: pct('granulation_pct'),
      infection: text('infection'),
      moisture: text('moisture'),
      edge: text('edge'),
      notes: text('notes'),
      provenance: provenance,
      cvRequestId: row['cv_request_id'] as String?,
      detectRequestId: row['detect_request_id'] as String?,
      boxOrigin: row['box_origin'] as String?,
      cvSummary: summary is Map ? Map<String, Object?>.from(summary) : const {},
      createdAt: created is String ? DateTime.tryParse(created) : null,
    );
  }

  static String _idText(Object? v) {
    if (v == null) throw const TimeAssessmentRecordException('wound_id missing');
    return v.toString();
  }

  /// Display value of [key] (percentages as given, labels verbatim).
  Object valueOf(String key) => switch (key) {
        'necrotic_pct' => necroticPct,
        'slough_pct' => sloughPct,
        'granulation_pct' => granulationPct,
        'infection' => infection,
        'moisture' => moisture,
        'edge' => edge,
        'notes' => notes,
        _ => throw ArgumentError.value(key, 'key'),
      };
}
