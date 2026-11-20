import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wound_repository/wound_repository.dart';

const wound = '0f8fad5b-d9cb-469f-a165-70867728950e';

Map<String, dynamic> okBody({List<Map<String, dynamic>>? evidence, String status = 'complete'}) => {
      'contract_version': 'verdasense.retrieval.v1',
      'request_id': 'r-1',
      'status': status,
      'evidence_mode': 'citations_only',
      'assessment': {
        'wound_id': wound,
        'values_used': {'moisture': 'High', 'necrotic_pct': 0},
      },
      'evidence': evidence ??
          [
            {'position': 1, 'parent_id': 'P1', 'source_id': 'S1', 'source_title': 'Wound Care Manual', 'section': 'Exudate',
             'location': {'page': 12}, 'rerank_rank': 2},
          ],
      'limitations': ['Research-stage supporting evidence; not a clinically validated dressing recommendation.'],
      'retrieval': {'kb_release_id': 'kb', 'config_id': 'cfg', 'delivered_parent_ids': ['P1'], 'selected_parent_ids': ['P1', 'P2'],
                    'context_tokens': 3900},
      'timings_ms': {'rerank_ms': 9000.5, 'backend_total_ms': 11000},
    };

EvidenceClient client(MockClient mock, {String? token = 't'}) =>
    EvidenceClient(baseUrl: Uri.parse('https://example.hf.space'), accessToken: () async => token, httpClient: mock);

void main() {
  test('sends only the wound id with the bearer token, parses citations', () async {
    late http.Request seen;
    final r = await client(MockClient((req) async {
      seen = req;
      return http.Response(jsonEncode(okBody()), 200);
    })).retrieve(wound);
    expect(seen.url.path, '/v1/research/retrieve');
    expect(seen.headers['Authorization'], 'Bearer t');
    expect(jsonDecode(seen.body), {'wound_id': wound});
    expect(r.hasEvidence, isTrue);
    expect(r.citations.single.sourceTitle, 'Wound Care Manual');
    expect(r.citations.single.locationText, 'page 12');
    expect(r.citations.single.excerpt, isNull);
    expect(r.valuesUsed['moisture'], 'High');
    expect(r.timingsMs['rerank_ms'], 9000.5);
    expect(r.deliveredParentIds, ['P1']);
  });

  test('insufficient evidence is not an error and has no citations', () async {
    final r = await client(MockClient((_) async => http.Response(jsonEncode(okBody(evidence: [], status: 'insufficient_evidence')), 200)))
        .retrieve(wound);
    expect(r.hasEvidence, isFalse);
  });

  test('status codes map to error kinds; no token means no request', () async {
    Future<EvidenceErrorKind> kindFor(int status, [String? code]) async {
      try {
        await client(MockClient((_) async => http.Response(jsonEncode({'error': {'code': code ?? 'x', 'message': 'm'}}), status)))
            .retrieve(wound);
      } on EvidenceException catch (e) {
        return e.kind;
      }
      throw StateError('no error');
    }

    expect(await kindFor(401), EvidenceErrorKind.unauthorized);
    expect(await kindFor(404), EvidenceErrorKind.notFound);
    expect(await kindFor(422, 'assessment_incomplete'), EvidenceErrorKind.incomplete);
    expect(await kindFor(503, 'kb_unavailable'), EvidenceErrorKind.notReady);
    expect(await kindFor(500), EvidenceErrorKind.badResponse);
    var calls = 0;
    await expectLater(
        client(MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }), token: null)
            .retrieve(wound),
        throwsA(isA<EvidenceException>().having((e) => e.kind, 'kind', EvidenceErrorKind.notSignedIn)));
    expect(calls, 0);
  });

  test('a body that is not verdasense.retrieval.v1 is rejected', () async {
    await expectLater(client(MockClient((_) async => http.Response(jsonEncode({'contract_version': 'other'}), 200))).retrieve(wound),
        throwsA(isA<EvidenceException>()));
  });
}
