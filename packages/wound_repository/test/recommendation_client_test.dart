import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wound_repository/wound_repository.dart';

const wound = '0f8fad5b-d9cb-469f-a165-70867728950e';

Map<String, dynamic> body(String status, {bool generated = false}) => {
      'contract_version': 'verdasense.recommendation.v1',
      'request_id': 'r',
      'status': status,
      'generated': generated,
      'recommendation': {
        'dressing_categories': status == 'deterministic_only'
            ? []
            : [
                {'code': 'FOAM', 'name': 'Foam (including silicone foam)', 'citation_refs': ['S1']}
              ],
        'explanation': 'x',
        'explanation_source': status == 'complete' ? 'llm' : 'deterministic',
        'cautions': ['c'],
        'referral_message': null,
      },
      'evidence': [
        {'ref': 'S1', 'source_id': 'S', 'title': 'Wound Care Manual', 'section': 'Exudate', 'location': {'page': 3}}
      ],
      'limitations': ['disclaimer', 'note'],
      'timings_ms': {'total': 9000, 'retrieval': 8000},
    };

RecommendationClient c(MockClient m, {String? token = 't'}) =>
    RecommendationClient(baseUrl: Uri.parse('https://x.hf.space'), accessToken: () async => token, httpClient: m);

void main() {
  test('sends only the wound id; parses the stable contract', () async {
    late http.Request seen;
    final r = await c(MockClient((req) async {
      seen = req;
      return http.Response(jsonEncode(body('complete', generated: true)), 200);
    })).recommend(wound);
    expect(seen.url.path, '/v1/research/recommend');
    expect(jsonDecode(seen.body), {'wound_id': wound});
    expect(seen.headers['Authorization'], 'Bearer t');
    expect((r.status, r.generated, r.categories.single.code), (RecommendationStatus.complete, true, 'FOAM'));
    expect(r.sources.single.locationText, 'page 3');
  });

  test('"generated" is never trusted without status complete', () async {
    final r = await c(MockClient((_) async => http.Response(jsonEncode(body('mock_test', generated: true)), 200))).recommend(wound);
    expect((r.status, r.generated), (RecommendationStatus.mockTest, false));
    final d = await c(MockClient((_) async => http.Response(jsonEncode(body('deterministic_only')), 200))).recommend(wound);
    expect(d.status, RecommendationStatus.deterministicOnly);
    expect(d.categories, isEmpty);
    final u = await c(MockClient((_) async => http.Response(jsonEncode(body('something_new')), 200))).recommend(wound);
    expect(u.status, RecommendationStatus.unknown);
  });

  test('errors and missing session', () async {
    Future<EvidenceErrorKind> kind(int s) async {
      try {
        await c(MockClient((_) async => http.Response('{"error":{"code":"x","message":"m"}}', s))).recommend(wound);
      } on EvidenceException catch (e) {
        return e.kind;
      }
      throw StateError('no error');
    }

    expect(await kind(401), EvidenceErrorKind.unauthorized);
    expect(await kind(404), EvidenceErrorKind.notFound);
    expect(await kind(503), EvidenceErrorKind.notReady);
    var calls = 0;
    await expectLater(
        c(MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }), token: null)
            .recommend(wound),
        throwsA(isA<EvidenceException>()));
    expect(calls, 0);
  });

  group('P4-C stream', () {
    String ev(String name, Map<String, dynamic> data) => 'event: $name\ndata: ${jsonEncode(data)}\n\n';

    Future<List<Object>> collect(Stream<RecommendationEvent> s) async {
      final got = <Object>[];
      final done = Completer<void>();
      s.listen((e) => got.add(e), onError: (Object e) {
        got.add(e);
      }, onDone: done.complete);
      await done.future;
      return got;
    }

    test('stage events then the stable result with cache metadata; POSTs the stream path', () async {
      late http.Request seen;
      final result = body('complete', generated: true)
        ..['cache'] = {
          'evidence': 'saved',
          'recommendation': 'saved',
          'saved_at': '2026-11-19T10:00:00Z',
          'saved_versions': 2,
          'regenerate': {'available': false, 'reason': 'Generation is switched off on the server.'},
        };
      final text = [
        ': open\n\n',
        ev('assessment_loaded', {'stage': 'assessment_loaded', 'seq': 1}),
        ': keepalive\n\n',
        ev('evidence_ready', {'stage': 'evidence_ready', 'seq': 2, 'source_count': 7, 'cached': true}),
        ev('complete', {'stage': 'complete', 'result': result}),
      ].join();
      final got = await collect(c(MockClient((req) async {
        seen = req;
        return http.Response(text, 200);
      })).recommendStream(wound));
      expect(seen.url.path, '/v1/research/recommend/stream');
      expect(jsonDecode(seen.body), {'wound_id': wound});
      expect(seen.headers['Authorization'], 'Bearer t');
      final events = got.cast<RecommendationEvent>();
      expect(events.map((e) => e.stage), ['assessment_loaded', 'evidence_ready', 'complete']);
      expect((events[1].sourceCount, events[1].cached), (7, true));
      final r = events.last.result!;
      expect(r.status, RecommendationStatus.complete);
      expect(r.generated, isTrue);
      expect(r.cache!.isSaved, isTrue);
      expect(r.cache!.savedVersions, 2);
      expect(r.cache!.savedAt, DateTime.utc(2026, 11, 19, 10));
      expect(r.cache!.regenerateAvailable, isFalse);
      expect(r.cache!.regenerateReason, 'Generation is switched off on the server.');
    });

    test('regenerate sends the explicit flag', () async {
      late http.Request seen;
      await collect(c(MockClient((req) async {
        seen = req;
        return http.Response(ev('complete', {'stage': 'complete', 'result': body('complete', generated: true)}), 200);
      })).recommendStream(wound, regenerate: true));
      expect(jsonDecode(seen.body), {'wound_id': wound, 'regenerate': true});
    });

    test('HTTP errors, server error events and early close become EvidenceException', () async {
      final unauthorized = await collect(c(MockClient((_) async =>
          http.Response('{"error":{"code":"auth_invalid","message":"m"}}', 401))).recommendStream(wound));
      expect((unauthorized.single as EvidenceException).kind, EvidenceErrorKind.unauthorized);
      final failed = await collect(c(MockClient((_) async =>
          http.Response(ev('error', {'stage': 'error', 'code': 'internal_error', 'message': 'boom'}), 200))).recommendStream(wound));
      expect((failed.single as EvidenceException).kind, EvidenceErrorKind.badResponse);
      final early = await collect(c(MockClient((_) async =>
          http.Response(ev('assessment_loaded', {'stage': 'assessment_loaded'}), 200))).recommendStream(wound));
      expect(early.first, isA<RecommendationEvent>());
      expect((early.last as EvidenceException).kind, EvidenceErrorKind.connection);
      final noToken = await collect(c(MockClient((_) async => http.Response('', 200)), token: null).recommendStream(wound));
      expect((noToken.single as EvidenceException).kind, EvidenceErrorKind.notSignedIn);
    });

    test('older backends without cache metadata still parse', () {
      final r = RecommendationResult.fromJson(body('deterministic_only'), Duration.zero);
      expect(r.cache, isNull);
    });
  });
}
