// Contract tests for verdasense.cv.v1 and the seven-field draft.
// No network: fixtures follow docs/P2A_UNIFIED_CV_CONTRACT.md and the value
// shapes observed in the CV Space sources (18 Nov 2026).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wound_repository/wound_repository.dart';

Map<String, dynamic> _ime(String raw, String? v6, double conf) => {
      'raw_label': raw,
      'v6_label': v6,
      'confidence': conf,
      'mapping_id': 'timenet-850b80f->v6-r1',
      'mapping_clinically_verified': false,
    };

/// A full, successful response. Tests copy and break parts of it.
Map<String, dynamic> _complete() => {
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'req-1',
      'status': 'complete',
      'image': {'width': 1000, 'height': 800, 'orientation_normalized': true},
      'detection': {
        'status': 'ok',
        'box_source': 'model',
        'confidence': 0.62,
        'confidence_kind': 'yolo_box_confidence',
        'bbox_xyxy': [100, 120, 600, 520],
      },
      'segmentation': {
        'status': 'ok',
        'mask_quality_score': 0.91,
        'score_kind': 'mobilesam_predicted_iou',
        'mask_accepted': true,
        'acceptance_threshold': 0.75,
        'area_px': 81234,
        'area_cm2': null,
        'images': {
          'overlay': {'url': 'https://example.test/o.webp', 'mime': 'image/webp'},
          'mask': {'url': 'https://example.test/m.webp', 'mime': 'image/webp'},
          'tissue_map': {'url': 'https://example.test/t.webp', 'mime': 'image/webp'},
        },
      },
      'tissue': {
        'status': 'ok',
        'necrotic_pct': 10.0,
        'slough_pct': 30.0,
        'granulation_pct': 60.0,
        'denominator': 'classified_wound_pixels',
        'cluster_quality': 0.48,
      },
      'ime': {
        'status': 'ok',
        'mask_source': 'timenet_independent_mobilesam',
        'infection': _ime('Non-Infected', 'Not infected', 0.81),
        'moisture': _ime('Wet', 'High', 0.66),
        'edge': _ime('Not Advancing', 'Non-advancing', 0.58),
      },
      'models': [
        {'stage': 'segmentation', 'service': 'qijingtee1227/WoundSegmenter', 'revision': '44d34ff'},
        {'stage': 'ime', 'service': 'Micole07/TIMENet', 'revision': '850b80f'},
      ],
      'timings_ms': {'detection': 900, 'segmentation': 2100, 'ime': 1800, 'total': 5200},
      'missing': ['edge:rolled_undermined_not_modelled'],
      'warnings': ['Research prototype output; not a clinical assessment.'],
      'error': null,
    };

CvAnalysisResult _parse(Map<String, dynamic> j) => CvAnalysisResult.fromJson(j);

void main() {
  group('parsing', () {
    test('complete response', () {
      final r = _parse(_complete());
      expect(r.status, CvOverallStatus.complete);
      expect(r.detection!.box!.toXyxy(), [100, 120, 600, 520]);
      expect(r.segmentation!.maskAccepted, isTrue);
      expect(r.segmentation!.overlay!.url, contains('o.webp'));
      expect(r.tissue!.total, 100);
      expect(r.ime!.moisture!.rawLabel, 'Wet');
      expect(r.ime!.moisture!.v6Label, 'High');
      expect(r.ime!.infection!.mappingClinicallyVerified, isFalse);
      expect(r.models.map((m) => m.service), contains('Micole07/TIMENet'));
      expect(r.timingsMs['total'], 5200);
      expect(r.missing, ['edge:rolled_undermined_not_modelled']);
    });

    test('wrong contract version or missing request id is rejected', () {
      expect(() => _parse(_complete()..['contract_version'] = 'v0'), throwsA(isA<CvContractException>()));
      expect(() => _parse(_complete()..remove('request_id')), throwsA(isA<CvContractException>()));
    });

    test('unknown stage or overall status is failed, never ok', () {
      final j = _complete()
        ..['status'] = 'mostly-fine'
        ..['segmentation']['status'] = 'great';
      final r = _parse(j);
      expect(r.status, CvOverallStatus.failed);
      expect(r.segmentation!.status, CvStageStatus.failed);
    });

    test('numbers sent as strings or booleans are not accepted', () {
      final j = _complete()
        ..['tissue']['slough_pct'] = '30.0'
        ..['detection']['confidence'] = true;
      final r = _parse(j);
      expect(r.tissue!.sloughPct, isNull);
      expect(r.detection!.confidence, isNull);
    });
  });

  group('missing and partial results', () {
    test('missing segmentation: tissue skipped, nothing invented', () {
      final j = _complete()
        ..['status'] = 'partial'
        ..['segmentation'] = {'status': 'unavailable'}
        ..['tissue'] = {'status': 'skipped'};
      final r = _parse(j);
      expect(r.status, CvOverallStatus.partial);
      expect(r.segmentation!.maskAccepted, isNull);
      expect(r.segmentation!.overlay, isNull);
      expect(r.tissue!.necroticPct, isNull);
      final d = TimeAssessmentDraft.fromCv(r);
      for (final k in ['necrotic_pct', 'slough_pct', 'granulation_pct']) {
        expect(d[k].value, isNull, reason: '$k must stay missing');
      }
      expect(d['infection'].value, 'Not infected', reason: 'IME still ok');
    });

    test('missing IME output leaves I/M/E empty', () {
      final j = _complete()
        ..['status'] = 'partial'
        ..['ime'] = {'status': 'unavailable'};
      final d = TimeAssessmentDraft.fromCv(_parse(j));
      for (final k in ['infection', 'moisture', 'edge']) {
        expect(d[k].value, isNull);
      }
      expect(d['necrotic_pct'].value, 10.0);
    });

    test('a missing tissue class is null, not 0, and blocks tissue prefill', () {
      final j = _complete()..['tissue'].remove('slough_pct');
      final r = _parse(j);
      expect(r.tissue!.sloughPct, isNull);
      expect(r.tissue!.isComplete, isFalse);
      expect(r.tissue!.total, isNull);
      final d = TimeAssessmentDraft.fromCv(r);
      expect(d['necrotic_pct'].value, isNull, reason: 'tissue is all-or-nothing');
    });

    test('a genuine 0 % is kept as 0', () {
      final j = _complete()
        ..['tissue']['necrotic_pct'] = 0
        ..['tissue']['slough_pct'] = 40.0;
      final d = TimeAssessmentDraft.fromCv(_parse(j));
      expect(d['necrotic_pct'].value, 0.0);
      expect(d['necrotic_pct'].source, FieldSource.modelPrediction);
    });

    test('rejected tissue stage is not used even if values are present', () {
      final j = _complete()..['tissue']['status'] = 'rejected';
      expect(TimeAssessmentDraft.fromCv(_parse(j))['granulation_pct'].value, isNull);
    });

    test('fully failed request fabricates no clinical values', () {
      final j = {
        'contract_version': 'verdasense.cv.v1',
        'request_id': 'req-2',
        'status': 'failed',
        'error': {'code': 'upstream_timeout', 'message': 'Segmentation service timed out'},
      };
      final r = _parse(j);
      expect(r.error!.code, 'upstream_timeout');
      final d = TimeAssessmentDraft.fromCv(r);
      expect(d.toV6Json().values.every((v) => v == null), isTrue);
      expect(d.validate().missing, kTimeFields);
    });
  });

  group('labels', () {
    test('a label outside the V6 vocabulary is not used', () {
      final j = _complete()
        ..['ime']['infection'] = _ime('Infected', 'Infected', 0.9) // raw model label, not V6
        ..['ime']['moisture'] = _ime('Wet', 'high', 0.9) // wrong case
        ..['ime']['edge'] = _ime('Not Advancing', null, 0.9); // no mapping
      final r = _parse(j);
      final d = TimeAssessmentDraft.fromCv(r);
      expect(d['infection'].value, isNull);
      expect(d['moisture'].value, isNull);
      expect(d['edge'].value, isNull);
      expect(r.ime!.infection!.rawLabel, 'Infected', reason: 'raw label preserved');
    });

    test('Rolled/undermined is a valid V6 label when the user picks it', () {
      final d = TimeAssessmentDraft.empty().edit('edge', 'Rolled/undermined');
      expect(d.validate().errors, isEmpty);
      expect(d['edge'].source, FieldSource.manualEntry);
    });
  });

  group('coordinates', () {
    test('COCO model box converts to Pascal VOC in the same pixels', () {
      final b = PixelBox.fromCoco(BoundingBoxModel(x: 10, y: 20, width: 30, height: 40),
          imageWidth: 100, imageHeight: 100);
      expect(b.toXyxy(), [10, 20, 40, 60]);
      expect(b.isValid, isTrue);
    });

    test('scaling to another resolution keeps the region', () {
      final b = const PixelBox(x1: 100, y1: 50, x2: 300, y2: 250, imageWidth: 4000, imageHeight: 3000)
          .scaledTo(2000, 1500);
      expect(b.toXyxy(), [50, 25, 150, 125]);
      expect(b.imageWidth, 2000);
    });

    test('box outside the image, inverted, or without image size is dropped', () {
      expect(PixelBox.tryParse([0, 0, 1200, 10], imageWidth: 1000, imageHeight: 800), isNull);
      expect(PixelBox.tryParse([50, 50, 10, 10], imageWidth: 1000, imageHeight: 800), isNull);
      expect(PixelBox.tryParse([0, 0, 10, 10], imageWidth: null, imageHeight: 800), isNull);
      final r = _parse(_complete()..['image'] = {});
      expect(r.detection!.box, isNull, reason: 'pixels without an image size are unusable');
    });
  });

  group('confidence kinds stay separate', () {
    test('high IME confidence does not make a rejected mask acceptable', () {
      final j = _complete()
        ..['status'] = 'partial'
        ..['detection']['confidence'] = 0.30
        ..['segmentation']['status'] = 'rejected'
        ..['segmentation']['mask_quality_score'] = 0.70
        ..['segmentation']['mask_accepted'] = false
        ..['tissue'] = {'status': 'skipped'}
        ..['ime']['infection'] = _ime('Infected', 'Locally infected', 0.97);
      final r = _parse(j);
      expect(r.segmentation!.maskAccepted, isFalse);
      expect(r.segmentation!.maskQualityScore, 0.70);
      expect(r.detection!.confidence, 0.30);
      expect(r.ime!.infection!.confidence, 0.97);
      final d = TimeAssessmentDraft.fromCv(r);
      expect(d['necrotic_pct'].value, isNull);
    });

    test('an IME "Locally infected" prediction is only a suggestion', () {
      final j = _complete()..['ime']['infection'] = _ime('Infected', 'Locally infected', 0.55);
      final d = TimeAssessmentDraft.fromCv(_parse(j)).edit('notes', '');
      final v = d.validate();
      expect(d['infection'].source, FieldSource.modelPrediction);
      expect(v.unconfirmed, contains('infection'));
      expect(v.isReady, isFalse);
    });
  });

  group('seven-field validation', () {
    TimeAssessmentDraft confirmedAll(TimeAssessmentDraft d) {
      for (final k in kTimeFields) {
        d = d.confirm(k);
      }
      return d;
    }

    test('CV prefill + user confirmation + notes is ready', () {
      var d = TimeAssessmentDraft.fromCv(_parse(_complete()));
      expect(d['notes'].value, isNull, reason: 'CV never writes notes');
      expect(d.validate().missing, ['notes']);
      d = confirmedAll(d).edit('notes', 'Patient reports more exudate since Monday.');
      final v = d.validate();
      expect(v.isReady, isTrue, reason: '${v.errors} ${v.missing} ${v.unconfirmed}');
      expect(d.cvRequestId, 'req-1');
      expect(d.toV6Json()['moisture'], 'High');
    });

    test('editing keeps the model value for provenance', () {
      final d = TimeAssessmentDraft.fromCv(_parse(_complete()));
      final changed = d.edit('moisture', 'Moderate');
      expect(changed['moisture'].source, FieldSource.manualCorrection);
      expect(changed['moisture'].modelValue, 'High');
      final same = d.edit('moisture', 'High');
      expect(same['moisture'].source, FieldSource.modelConfirmed);
    });

    test('rounded upstream percentages that miss 100 are flagged, not rescaled', () {
      final j = _complete()
        ..['tissue']['necrotic_pct'] = 33.3
        ..['tissue']['slough_pct'] = 33.3
        ..['tissue']['granulation_pct'] = 33.3;
      final d = confirmedAll(TimeAssessmentDraft.fromCv(_parse(j))).edit('notes', '');
      expect(d.validate().errors, contains('TISSUE_TOTAL_NOT_100_WITHIN_1E-8'));
      expect(d['granulation_pct'].value, 33.3, reason: 'value untouched');
    });

    test('range, nonviable total, label and notes rules', () {
      final d = TimeAssessmentDraft.empty()
          .edit('necrotic_pct', 70)
          .edit('slough_pct', 40)
          .edit('granulation_pct', -10)
          .edit('infection', 'infected')
          .edit('moisture', 'Low')
          .edit('edge', 'Advancing')
          .edit('notes', 'x' * (kNotesMaxLength + 1));
      final e = d.validate().errors;
      expect(e, containsAll(['granulation_pct:NONFINITE_OR_RANGE', 'NONVIABLE_TOTAL_EXCEEDS_100',
          'infection:UNRECOGNIZED_LABEL', 'notes:INVALID_TEXT']));
    });

    test('a number given as text is a type error', () {
      final d = TimeAssessmentDraft.empty().edit('slough_pct', '25');
      expect(d.validate().errors, contains('slough_pct:INVALID_NUMBER_TYPE'));
    });

    test('unknown field name is refused', () {
      expect(() => TimeAssessmentDraft.empty().edit('wound_size', 3), throwsArgumentError);
    });
  });

  test('mocked transport: POST /v1/cv/analyze → parse → draft', () async {
    final client = MockClient((req) async {
      expect(req.method, 'POST');
      expect(req.url.path, '/v1/cv/analyze');
      return http.Response(jsonEncode(_complete()), 200, headers: {'content-type': 'application/json'});
    });
    final resp = await client.post(Uri.parse('http://127.0.0.1:8010/v1/cv/analyze'), body: '{}');
    final r = CvAnalysisResult.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
    final d = TimeAssessmentDraft.fromCv(r);
    expect(d['granulation_pct'].value, 60.0);
    expect(d.validate().unconfirmed.length, 6);
  });
}
