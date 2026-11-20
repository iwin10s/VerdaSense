// Unified CV flow in UploadBloc (verdasense.cv.v1): YOLO first, the user's
// confirmed box, /analyze, then the T.I.M.E. review before saving.
// The real CvAnalysisClient runs over a mock HTTP transport.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:wound_repository/wound_repository.dart';
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

const _webp = 'UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==';
final File _photo = File('test/fixtures/exif_orientation_6.jpg'); // decodes (EXIF applied) to 30 × 40

class _Repo implements WoundRepository {
  final legacyCalls = <List<BoundingBoxModel>>[];
  final saves = <({List<BoundingBoxModel> boxes, InferenceResult inference, double? ppc})>[];

  @override
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  }) async {
    legacyCalls.add(boxes);
    throw StateError('legacy Space must not be called in unified mode');
  }

  @override
  Future<void> saveWoundWithResults({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    saves.add((boxes: boxes, inference: inference, ppc: pixelsPerCm));
  }

  /// Unified CV saves through saveWoundCheck + saveTimeAssessment.
  Object? failCheck, failAssessment;
  final assessments = <TimeAssessmentRecord>[];
  int assessmentAttempts = 0;

  @override
  Future<String> saveWoundCheck({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    if (failCheck != null) throw failCheck!;
    saves.add((boxes: boxes, inference: inference, ppc: pixelsPerCm));
    return '${100 + saves.length}';
  }

  @override
  Future<TimeAssessmentRecord> saveTimeAssessment(TimeAssessmentRecord record) async {
    assessmentAttempts++;
    if (failAssessment != null) throw failAssessment!;
    assessments.add(record);
    return record;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> detectBody({int w = 30, int h = 40, List<num>? box = const [3, 4, 21, 32]}) => {
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'det-1',
      'status': box == null ? 'failed' : 'complete',
      'image': {'width': w, 'height': h},
      'detection': box == null
          ? {'status': 'rejected', 'box_source': 'model'}
          : {'status': 'ok', 'box_source': 'model', 'box_origin': 'yolo', 'confidence': 0.78, 'bbox_xyxy': box},
      if (box == null) 'error': {'code': 'no_wound_detected', 'message': 'No wound detected; draw a box around the wound.'},
    };

Map<String, dynamic> analyzeBody({bool accepted = true, int w = 30, int h = 40}) => {
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'ana-1',
      'status': accepted ? 'complete' : 'partial',
      'image': {'width': w, 'height': h},
      'detection': {'status': 'not_requested', 'box_source': 'model', 'bbox_xyxy': [3, 4, 21, 32]},
      'segmentation': {
        'status': accepted ? 'ok' : 'rejected', 'mask_quality_score': accepted ? 0.93 : 0.6, 'mask_accepted': accepted,
        'area_px': accepted ? 300 : null,
        'images': accepted
            ? {for (final k in ['overlay', 'mask', 'tissue_map']) k: {'b64': _webp, 'mime': 'image/webp'}}
            : {},
      },
      'tissue': accepted
          ? {'status': 'ok', 'necrotic_pct': 10.0, 'slough_pct': 30.0, 'granulation_pct': 60.0}
          : {'status': 'skipped'},
      'ime': {
        'status': 'ok',
        'infection': {'raw_label': 'Non-Infected', 'v6_label': 'Not infected', 'confidence': 0.89},
        'moisture': {'raw_label': 'Moderate', 'v6_label': 'Moderate', 'confidence': 0.82},
        'edge': {'raw_label': 'Not Advancing', 'v6_label': 'Non-advancing', 'confidence': 0.99},
      },
    };

class _Backend {
  final requests = <({String path, Map<String, String> fields})>[];
  Map<String, dynamic> detect = detectBody();
  Map<String, dynamic> analyze = analyzeBody();
  int status = 200;
  Object? throwOnAnalyze;

  Future<http.Response> handle(http.Request req) async {
    final fields = <String, String>{
      // latin1: the multipart body holds raw JPEG bytes, which aren't UTF-8.
      for (final m in RegExp(r'name="([^"]+)"\r\n\r\n([^\r]*)').allMatches(latin1.decode(req.bodyBytes)))
        m.group(1)!: m.group(2)!,
    };
    requests.add((path: req.url.path, fields: fields));
    if (req.url.path.endsWith('/analyze') && throwOnAnalyze != null) throw throwOnAnalyze!;
    if (status != 200) {
      return http.Response(jsonEncode({'error': {'code': 'auth_invalid', 'message': 'expired'}}), status);
    }
    return http.Response(jsonEncode(req.url.path.endsWith('/detect') ? detect : analyze), 200);
  }

  int count(String route) => requests.where((r) => r.path == '/v1/cv/$route').length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Repo repo;
  late _Backend backend;
  late UploadBloc bloc;

  Future<void> settle(bool Function() until) async {
    for (var i = 0; i < 100 && !until(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }

  setUp(() {
    repo = _Repo();
    backend = _Backend();
    final client = CvAnalysisClient(
      baseUrl: Uri.parse('http://10.0.2.2:8010'),
      accessToken: () async => 'synthetic-token',
      httpClient: MockClient(backend.handle),
    );
    bloc = UploadBloc(woundRepository: repo, cvClient: client);
  });
  tearDown(() => bloc.close());

  Future<void> detect() async {
    bloc
      ..add(UploadImageCaptured(_photo))
      ..add(const UploadDetectRequested());
    await settle(() => bloc.state.detectStatus != CvDetectStatus.idle && bloc.state.detectStatus != CvDetectStatus.detecting);
  }

  // UI 300 × 400 shows the 30 × 40 photo at scale 10 with no letterbox.
  Future<void> analyse(List<Rect> uiBoxes, {CvBoxOrigin? origin}) async {
    bloc
      ..add(const UploadUiImageSizeUpdated(300, 400))
      ..add(UploadSaved(uiBoxes, origin: origin));
    await settle(() => bloc.state.status != UploadStatus.saving && bloc.state.status != UploadStatus.initial);
  }

  group('YOLO first', () {
    test('detects once per photo and maps the box into decoded pixels', () async {
      await detect();
      expect(bloc.state.detectStatus, CvDetectStatus.suggested);
      expect(bloc.state.suggestedBox, const Rect.fromLTRB(3, 4, 21, 32));
      expect(bloc.state.decodedImageSize, const Size(30, 40), reason: 'EXIF orientation applied by the decoder');
      bloc.add(const UploadDetectRequested()); // e.g. a rebuild
      await settle(() => false);
      expect(backend.count('detect'), 1, reason: 'no duplicate YOLO call');
      expect(backend.requests.single.fields.containsKey('bbox_xyxy'), isFalse);
    });

    test('a downscaled backend image is scaled back to the photo', () async {
      backend.detect = detectBody(w: 15, h: 20, box: [1.5, 2, 10.5, 16]);
      await detect();
      expect(bloc.state.suggestedBox, const Rect.fromLTRB(3, 4, 21, 32));
    });

    test('different orientation is not guessed: manual drawing instead', () async {
      backend.detect = detectBody(w: 40, h: 30, box: [3, 4, 21, 28]);
      await detect();
      expect((bloc.state.detectStatus, bloc.state.suggestedBox), (CvDetectStatus.failed, null));
    });

    test('no wound found -> manual fallback', () async {
      backend.detect = detectBody(box: null);
      await detect();
      expect((bloc.state.detectStatus, bloc.state.suggestedBox), (CvDetectStatus.notFound, null));
    });

    test('expired session -> failed (signedOut); retry calls again', () async {
      backend.status = 401;
      await detect();
      expect((bloc.state.detectStatus, bloc.state.detectFailure), (CvDetectStatus.failed, UploadFailure.signedOut));
      backend.status = 200;
      bloc.add(const UploadDetectRequested(retry: true));
      await settle(() => bloc.state.detectStatus == CvDetectStatus.suggested);
      expect(backend.count('detect'), 2);
    });

    test('a new photo resets detection', () async {
      await detect();
      bloc.add(UploadImageCaptured(File('test/fixtures/exif_orientation_6.jpg')));
      await settle(() => false);
      expect((bloc.state.detectStatus, bloc.state.suggestedBox), (CvDetectStatus.idle, null));
    });
  });

  group('confirmed box -> analyze -> review -> save', () {
    test('accepted YOLO box: exact box, yolo_confirmed, one YOLO call, review before saving', () async {
      await detect();
      await analyse([const Rect.fromLTRB(30, 40, 210, 320)], origin: CvBoxOrigin.yoloConfirmed);
      expect(bloc.state.status, UploadStatus.reviewing);
      expect(repo.saves, isEmpty, reason: 'nothing saved before the review');
      expect(repo.legacyCalls, isEmpty);
      expect((backend.count('detect'), backend.count('analyze')), (1, 1));
      final f = backend.requests.last.fields;
      expect(jsonDecode(f['bbox_xyxy']!), [3, 4, 21, 32]);
      expect((f['coord_image_width'], f['coord_image_height']), ('30', '40'));
      expect((f['box_origin'], f['detect_request_id']), ('yolo_confirmed', 'det-1'));
      expect(bloc.state.cvResult!.requestId, 'ana-1');

      final incomplete = TimeAssessmentDraft.fromCv(bloc.state.cvResult!);
      bloc.add(UploadAssessmentConfirmed(incomplete));
      await settle(() => false);
      expect(repo.saves, isEmpty, reason: 'an unconfirmed assessment cannot save');

      var ready = incomplete.edit('notes', '');
      for (final k in kTimeFields) {
        ready = ready.confirm(k);
      }
      bloc.add(UploadAssessmentConfirmed(ready));
      await settle(() => bloc.state.status == UploadStatus.success);
      expect(bloc.state.status, UploadStatus.success);
      final saved = repo.saves.single;
      expect(saved.boxes.single.x, 3);
      expect(saved.inference.overlayBytes, isNotEmpty);
      expect(saved.inference.tissueComposition!.totalPixels, 300);
      expect(saved.inference.tissueComposition!.bestK, isNull);
      expect(bloc.state.assessment!['moisture'].source, FieldSource.modelConfirmed);
      // The assessment is linked to exactly the saved check.
      final a = repo.assessments.single;
      expect(a.woundId, '101');
      expect(bloc.state.savedWoundId, '101');
      expect((a.necroticPct, a.sloughPct, a.granulationPct), (10.0, 30.0, 60.0));
      expect((a.infection, a.moisture, a.edge, a.notes), ('Not infected', 'Moderate', 'Non-advancing', ''));
      expect((a.cvRequestId, a.detectRequestId, a.boxOrigin), ('ana-1', 'det-1', 'yolo_confirmed'));
      expect(a.provenance['moisture']!.source, 'model_confirmed');
      expect(a.provenance['moisture']!.rawLabel, 'Moderate');
      expect(a.provenance['notes']!.source, 'manual_entry');
    });

    Future<TimeAssessmentDraft> readyDraft() async {
      await detect();
      await analyse([const Rect.fromLTRB(30, 40, 210, 320)], origin: CvBoxOrigin.yoloConfirmed);
      var d = TimeAssessmentDraft.fromCv(bloc.state.cvResult!).edit('notes', 'Pain at night');
      for (final k in kTimeFields) {
        d = d.confirm(k);
      }
      return d.edit('moisture', 'High'); // a correction
    }

    test('assessment save fails: check kept, retry saves only the assessment', () async {
      final draft = await readyDraft();
      repo.failAssessment = StateError('network');
      bloc.add(UploadAssessmentConfirmed(draft));
      await settle(() => bloc.state.status == UploadStatus.error);
      expect((bloc.state.status, bloc.state.failure), (UploadStatus.error, UploadFailure.assessmentNotSaved));
      expect(repo.saves, hasLength(1));
      expect(bloc.state.savedWoundId, '101');
      expect(bloc.state.pendingInference, isNotNull, reason: 'held for the retry');

      repo.failAssessment = null;
      bloc.add(const UploadRetryRequested());
      await settle(() => bloc.state.status == UploadStatus.success);
      expect(bloc.state.status, UploadStatus.success);
      expect(repo.saves, hasLength(1), reason: 'no second check');
      expect(repo.assessmentAttempts, 2);
      final a = repo.assessments.single;
      expect(a.woundId, '101');
      expect(a.moisture, 'High');
      expect(a.provenance['moisture']!.source, 'manual_correction');
      expect(a.provenance['moisture']!.modelValue, 'Moderate');
      expect(a.notes, 'Pain at night');
      expect((backend.count('detect'), backend.count('analyze')), (1, 1), reason: 'no CV call on retry');
    });

    test('Save again from the review after an assessment failure also skips the check', () async {
      final draft = await readyDraft();
      repo.failAssessment = StateError('network');
      bloc.add(UploadAssessmentConfirmed(draft));
      await settle(() => bloc.state.status == UploadStatus.error);
      repo.failAssessment = null;
      bloc.add(UploadAssessmentConfirmed(draft));
      await settle(() => bloc.state.status == UploadStatus.success);
      expect((repo.saves.length, repo.assessments.length), (1, 1));
    });

    test('check save fails: savingFailed, no assessment written', () async {
      final draft = await readyDraft();
      repo.failCheck = StateError('storage');
      bloc.add(UploadAssessmentConfirmed(draft));
      await settle(() => bloc.state.status == UploadStatus.error);
      expect(bloc.state.failure, UploadFailure.savingFailed);
      expect(bloc.state.savedWoundId, isNull);
      expect(repo.assessmentAttempts, 0);
    });

    test('a moved or redrawn box is user_drawn, in decoded pixels', () async {
      await detect();
      await analyse([const Rect.fromLTRB(50, 60, 250, 360)], origin: CvBoxOrigin.userDrawn);
      final f = backend.requests.last.fields;
      expect(jsonDecode(f['bbox_xyxy']!), [5, 6, 25, 36]);
      expect(f['box_origin'], 'user_drawn');
      expect(backend.count('detect'), 1);
    });

    test('one wound per check', () async {
      await detect();
      await analyse([const Rect.fromLTRB(30, 40, 120, 160), const Rect.fromLTRB(150, 200, 280, 380)]);
      expect((bloc.state.status, bloc.state.failure), (UploadStatus.error, UploadFailure.boxOutsidePhoto));
      expect(backend.count('analyze'), 0);
    });

    test('rejected outline -> "no wound in the box", nothing saved (backend mask_accepted, no 0.80 rule)', () async {
      backend.analyze = analyzeBody(accepted: false);
      await detect();
      await analyse([const Rect.fromLTRB(30, 40, 210, 320)], origin: CvBoxOrigin.yoloConfirmed);
      expect((bloc.state.status, bloc.state.failure), (UploadStatus.error, UploadFailure.noWound));
      expect(repo.saves, isEmpty);
    });

    test('expired session and backend down map to readable failures', () async {
      await detect();
      backend.status = 401;
      await analyse([const Rect.fromLTRB(30, 40, 210, 320)]);
      expect(bloc.state.failure, UploadFailure.signedOut);
      backend
        ..status = 200
        ..throwOnAnalyze = http.ClientException('Connection refused');
      bloc.add(const UploadRetryRequested());
      await settle(() => bloc.state.status == UploadStatus.error && bloc.state.failure == UploadFailure.noConnection);
      expect(bloc.state.failure, UploadFailure.noConnection);
    });

    test('any other analyse error -> unexpected with Try again, never stuck on progress', () async {
      await detect();
      backend.throwOnAnalyze = StateError('synthetic failure outside the CV error types');
      await analyse([const Rect.fromLTRB(30, 40, 210, 320)]);
      expect((bloc.state.status, bloc.state.failure), (UploadStatus.error, UploadFailure.unexpected));
      expect(repo.saves, isEmpty);
    });

    test('backend image of a different shape is not saved', () async {
      backend.analyze = analyzeBody(w: 40, h: 30);
      await detect();
      await analyse([const Rect.fromLTRB(30, 40, 210, 320)]);
      expect((bloc.state.status, bloc.state.failure), (UploadStatus.error, UploadFailure.rejected));
    });
  });

  test('legacy flow untouched when no CV client is configured', () {
    final legacy = UploadBloc(woundRepository: repo);
    expect(legacy.usesUnifiedCv, isFalse);
    legacy.add(const UploadDetectRequested());
    expect(backend.requests, isEmpty);
    legacy.close();
  });

  test('WEBP bytes decode to the stored image bytes', () {
    expect(base64Decode(_webp), isA<Uint8List>());
  });
}
