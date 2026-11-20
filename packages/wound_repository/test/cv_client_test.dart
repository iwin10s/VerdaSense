// CvAnalysisClient + CvInferenceAdapter. Mock HTTP only; no network.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wound_repository/wound_repository.dart';

// A real 1x1 WEBP (lossless), base64.
const _webp = 'UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==';

Map<String, dynamic> _detect() => {
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'det-1',
      'config_version': 'c',
      'status': 'complete',
      'image': {'width': 810, 'height': 1080},
      'detection': {
        'status': 'ok', 'box_source': 'model', 'box_origin': 'yolo', 'confidence': 0.78,
        'confidence_kind': 'yolo_box_confidence', 'bbox_xyxy': [201.1, 248.9, 559.0, 785.9],
      },
    };

Map<String, dynamic> _analyze({int w = 810, int h = 1080, String segStatus = 'ok', bool accepted = true,
        Map<String, dynamic>? tissue, bool images = true}) =>
    {
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'ana-1',
      'status': 'complete',
      'image': {'width': w, 'height': h},
      'segmentation': {
        'status': segStatus, 'mask_quality_score': 0.93, 'mask_accepted': accepted, 'area_px': 77094,
        'images': images
            ? {
                'overlay': {'b64': _webp, 'mime': 'image/webp'},
                'mask': {'b64': _webp, 'mime': 'image/webp'},
                'tissue_map': {'b64': _webp, 'mime': 'image/webp'},
              }
            : {},
      },
      'tissue': tissue ??
          {'status': 'ok', 'necrotic_pct': 0.0, 'slough_pct': 0.0, 'granulation_pct': 100.0},
    };

void main() {
  late File photo;
  setUpAll(() async {
    photo = File('${(await Directory.systemTemp.createTemp('cvc')).path}/w.jpg')..writeAsBytesSync([1, 2, 3]);
  });

  CvAnalysisClient client(MockClient mock, {String? token = 'tok'}) =>
      CvAnalysisClient(baseUrl: Uri.parse('http://10.0.2.2:8010'), accessToken: () async => token, httpClient: mock);

  group('CvAnalysisClient', () {
    test('detect sends the photo with the bearer token and parses the suggestion', () async {
      late http.BaseRequest seen;
      String? body;
      final c = client(MockClient((req) async {
        seen = req;
        body = req.body;
        return http.Response(jsonEncode(_detect()), 200);
      }));
      final r = await c.detect(photo, clientRequestId: 'c-1');
      expect(seen.url.toString(), 'http://10.0.2.2:8010/v1/cv/detect');
      expect(seen.headers['Authorization'], 'Bearer tok');
      expect(body, contains('name="file"'));
      expect(body, contains('name="client_request_id"'));
      expect(body, isNot(contains('bbox_xyxy')), reason: 'detect sends no box');
      expect(r.result.detection!.box!.toXyxy(), [201.1, 248.9, 559.0, 785.9]);
      expect(r.elapsed, isA<Duration>());
    });

    test('analyze sends one box, its image size, origin and detect id', () async {
      String? body;
      final c = client(MockClient((req) async {
        expect(req.url.path, '/v1/cv/analyze');
        body = req.body;
        return http.Response(jsonEncode(_analyze()), 200);
      }));
      const box = PixelBox(x1: 10, y1: 20, x2: 300.5, y2: 400, imageWidth: 810, imageHeight: 1080);
      await c.analyze(photo, box: box, origin: CvBoxOrigin.yoloConfirmed, detectRequestId: 'det-1', pixelsPerCm: 42.5);
      String field(String name) => RegExp('name="$name"\\r\\n\\r\\n([^\\r]*)').firstMatch(body!)!.group(1)!;
      expect(jsonDecode(field('bbox_xyxy')), [10, 20, 300.5, 400]);
      expect((field('coord_image_width'), field('coord_image_height')), ('810', '1080'));
      expect(field('box_origin'), 'yolo_confirmed');
      expect(field('detect_request_id'), 'det-1');
      expect(field('pixels_per_cm'), '42.5');
      expect(body, isNot(contains('name="stages"')));
    });

    test('invalid box is refused before any request', () async {
      var calls = 0;
      final c = client(MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }));
      const bad = PixelBox(x1: 50, y1: 50, x2: 20, y2: 80, imageWidth: 100, imageHeight: 100);
      expect(() => c.analyze(photo, box: bad, origin: CvBoxOrigin.userDrawn),
          throwsA(isA<CvApiException>().having((e) => e.code, 'code', 'invalid_bbox')));
      expect(calls, 0);
    });

    test('no session: nothing is sent', () async {
      var calls = 0;
      final c = client(MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }), token: null);
      await expectLater(c.detect(photo), throwsA(isA<CvApiException>().having((e) => e.kind, 'kind', CvApiErrorKind.notSignedIn)));
      expect(calls, 0);
    });

    test('HTTP errors map to kinds and keep the backend code', () async {
      Future<CvApiException> failWith(int status, Map<String, dynamic> body) async {
        final c = client(MockClient((_) async => http.Response(jsonEncode(body), status)));
        try {
          await c.detect(photo);
        } on CvApiException catch (e) {
          return e;
        }
        throw TestFailure('expected a CvApiException for HTTP $status');
      }

      final err = {'error': {'code': 'auth_invalid', 'message': 'Access token is invalid or expired.'}};
      expect((await failWith(401, err)).kind, CvApiErrorKind.unauthorized);
      expect((await failWith(503, {'error': {'code': 'auth_not_configured', 'message': 'x'}})).kind,
          CvApiErrorKind.serviceUnavailable);
      final bad = await failWith(422, {'error': {'code': 'orientation_mismatch', 'message': 'x'}});
      expect((bad.kind, bad.code), (CvApiErrorKind.badRequest, 'orientation_mismatch'));
      expect((await failWith(500, {})).kind, CvApiErrorKind.badResponse);
      expect((await failWith(200, {'contract_version': 'v0'})).kind, CvApiErrorKind.badResponse);
    });

    test('connection refused and timeout map to kinds; one attempt only', () async {
      var calls = 0;
      final refused = client(MockClient((_) async {
        calls++;
        throw http.ClientException('Connection refused');
      }));
      await expectLater(refused.detect(photo),
          throwsA(isA<CvApiException>().having((e) => e.kind, 'kind', CvApiErrorKind.connection)));
      expect(calls, 1);
      final slow = CvAnalysisClient(
        baseUrl: Uri.parse('http://10.0.2.2:8010'),
        accessToken: () async => 't',
        timeout: const Duration(milliseconds: 20),
        httpClient: MockClient((_) => Future.delayed(const Duration(seconds: 1), () => http.Response('{}', 200))),
      );
      await expectLater(slow.detect(photo),
          throwsA(isA<CvApiException>().having((e) => e.kind, 'kind', CvApiErrorKind.timeout)));
    });

    test('a 200 "no wound" result is returned, not thrown', () async {
      final c = client(MockClient((_) async => http.Response(
          jsonEncode({
            'contract_version': 'verdasense.cv.v1', 'request_id': 'd', 'status': 'failed',
            'detection': {'status': 'rejected', 'box_source': 'model'},
            'error': {'code': 'no_wound_detected', 'message': 'No wound detected; draw a box around the wound.'},
          }),
          200)));
      final r = (await c.detect(photo)).result;
      expect((r.status, r.detection!.status, r.error!.code),
          (CvOverallStatus.failed, CvStageStatus.rejected, 'no_wound_detected'));
    });
  });

  group('CvInferenceAdapter', () {
    CvAnalysisResult parse(Map<String, dynamic> j) => CvAnalysisResult.fromJson(j);

    test('accepted mask: WEBP images decoded, tissue kept, best_k not invented', () {
      final inf = CvInferenceAdapter.toInferenceResult(parse(_analyze()), appImageWidth: 810, appImageHeight: 1080);
      expect(inf.overlayBytes.sublist(0, 4), utf8.encode('RIFF'));
      expect(inf.scores, [0.93]);
      final t = inf.tissueComposition!;
      expect((t.granulationPercent, t.sloughPercent, t.necroticPercent), (100.0, 0.0, 0.0));
      expect((t.bestK, t.unclassifiedPixels), (null, null));
      expect(t.totalPixels, 77094);
    });

    test('mask area rescaled when the backend analysed a downscaled image', () {
      final inf = CvInferenceAdapter.toInferenceResult(parse(_analyze(w: 2048, h: 1536)),
          appImageWidth: 4096, appImageHeight: 3072);
      expect(inf.tissueComposition!.totalPixels, 77094 * 4);
      expect(CvInferenceAdapter.maskPixelsInAppImage(100, 2048, 1536, 4000, 3000), 381);
    });

    test('rejected or unavailable outline is unusable (no 0.80 rule involved)', () {
      expect(() => CvInferenceAdapter.toInferenceResult(parse(_analyze(segStatus: 'rejected', accepted: false)),
              appImageWidth: 810, appImageHeight: 1080),
          throwsA(isA<CvUnusableResult>().having((e) => e.reason, 'reason', CvUnusableReason.outlineRejected)));
      expect(() => CvInferenceAdapter.toInferenceResult(parse(_analyze(segStatus: 'unavailable')),
              appImageWidth: 810, appImageHeight: 1080),
          throwsA(isA<CvUnusableResult>().having((e) => e.reason, 'r', CvUnusableReason.segmentationUnavailable)));
      expect(() => CvInferenceAdapter.toInferenceResult(parse(_analyze(images: false)),
              appImageWidth: 810, appImageHeight: 1080),
          throwsA(isA<CvUnusableResult>().having((e) => e.reason, 'r', CvUnusableReason.imagesMissing)));
      expect(() => CvInferenceAdapter.toInferenceResult(parse(_analyze()), appImageWidth: 1080, appImageHeight: 810),
          throwsA(isA<CvUnusableResult>().having((e) => e.reason, 'r', CvUnusableReason.imageSizeMismatch)));
    });

    test('missing tissue: no composition (not zeros); a true zero is kept', () {
      final missing = CvInferenceAdapter.toInferenceResult(
          parse(_analyze(tissue: {'status': 'rejected'})), appImageWidth: 810, appImageHeight: 1080);
      expect(missing.tissueComposition, isNull);
      final zero = CvInferenceAdapter.toInferenceResult(
          parse(_analyze(tissue: {'status': 'ok', 'necrotic_pct': 0, 'slough_pct': 40.0, 'granulation_pct': 60.0})),
          appImageWidth: 810, appImageHeight: 1080);
      expect(zero.tissueComposition!.necroticPercent, 0.0);
    });
  });
}
