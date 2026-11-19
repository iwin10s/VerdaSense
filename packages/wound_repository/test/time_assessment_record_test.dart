import 'package:flutter_test/flutter_test.dart';
import 'package:wound_repository/wound_repository.dart';

CvAnalysisResult _cv() => CvAnalysisResult.fromJson({
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'ana-9',
      'status': 'complete',
      'image': {'width': 30, 'height': 40},
      'segmentation': {'status': 'ok', 'mask_accepted': true, 'mask_quality_score': 0.93, 'area_px': 300},
      'tissue': {'status': 'ok', 'necrotic_pct': 0.0, 'slough_pct': 0.0, 'granulation_pct': 100.0},
      'ime': {
        'status': 'ok',
        'infection': {'raw_label': 'Non-Infected', 'v6_label': 'Not infected', 'confidence': 0.89,
                      'mapping_id': 'timenet-850b80f->v6-r1'},
        'moisture': {'raw_label': 'Wet', 'v6_label': 'High', 'confidence': 0.66},
        'edge': {'raw_label': 'Not Advancing', 'v6_label': 'Non-advancing', 'confidence': 0.99},
      },
    });

TimeAssessmentDraft _ready() {
  var d = TimeAssessmentDraft.fromCv(_cv()).edit('notes', 'More fluid');
  for (final k in kTimeFields) {
    d = d.confirm(k);
  }
  return d.edit('necrotic_pct', 10.0).edit('granulation_pct', 90.0).edit('edge', 'Rolled/undermined');
}

void main() {
  test('from a ready draft: final values and model values kept apart', () {
    final r = TimeAssessmentRecord.fromDraft(
        woundId: '123', draft: _ready(), cv: _cv(), boxOrigin: 'user_drawn', detectRequestId: 'det-9');
    expect((r.necroticPct, r.sloughPct, r.granulationPct), (10.0, 0.0, 90.0));
    expect(r.edge, 'Rolled/undermined');
    expect(r.provenance['edge']!.source, 'manual_correction');
    expect(r.provenance['edge']!.modelValue, 'Non-advancing');
    expect(r.provenance['edge']!.rawLabel, 'Not Advancing');
    expect(r.provenance['moisture']!.source, 'model_confirmed');
    expect(r.provenance['moisture']!.rawLabel, 'Wet');
    expect(r.provenance['moisture']!.confidence, 0.66);
    expect(r.provenance['notes']!.source, 'manual_entry');
    expect(r.cvRequestId, 'ana-9');
    final ime = r.cvSummary['ime'] as Map;
    expect(ime['mapping_id'], 'timenet-850b80f->v6-r1');
    expect(ime['mapping_clinically_verified'], false);
  });

  test('unconfirmed or incomplete drafts are refused', () {
    expect(() => TimeAssessmentRecord.fromDraft(woundId: '1', draft: TimeAssessmentDraft.fromCv(_cv())),
        throwsA(isA<TimeAssessmentRecordException>()));
    expect(() => TimeAssessmentRecord.fromDraft(woundId: '1', draft: TimeAssessmentDraft.empty()),
        throwsA(isA<TimeAssessmentRecordException>()));
  });

  test('insert row -> stored row -> record round-trips exactly', () {
    final r = TimeAssessmentRecord.fromDraft(woundId: '123', draft: _ready(), cv: _cv(), boxOrigin: 'user_drawn');
    final row = r.toInsertRow(userId: 'u-1');
    expect(row['wound_id'], 123, reason: 'bigint ids are sent as numbers');
    expect(row['user_id'], 'u-1');
    expect((row['field_provenance'] as Map).keys.toSet(), kTimeFields.toSet());
    final back = TimeAssessmentRecord.fromRow({...row, 'id': 'x', 'created_at': '2026-11-18T01:02:03Z'});
    for (final k in kTimeFields) {
      expect(back.valueOf(k), r.valueOf(k), reason: k);
      expect(back.provenance[k]!.source, r.provenance[k]!.source, reason: k);
    }
    expect(back.woundId, '123');
    expect(back.createdAt, DateTime.utc(2026, 11, 18, 1, 2, 3));
  });

  test('uuid wound ids stay text', () {
    expect(TimeAssessmentRecord.woundIdValue('0f8fad5b-d9cb-469f-a165-70867728950e'),
        '0f8fad5b-d9cb-469f-a165-70867728950e');
  });

  test('a stored row without full provenance is rejected, not guessed', () {
    final row = TimeAssessmentRecord.fromDraft(woundId: '1', draft: _ready(), cv: _cv()).toInsertRow(userId: 'u');
    (row['field_provenance'] as Map).remove('moisture');
    expect(() => TimeAssessmentRecord.fromRow(row), throwsA(isA<TimeAssessmentRecordException>()));
  });
}
