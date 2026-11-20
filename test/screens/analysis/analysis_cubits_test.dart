// The cubits behind the T.I.M.E. card, supporting evidence and dressing
// recommendation: one request per opening, retry only on request, and no
// state after close. Screens' rendering is covered by their widget tests.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verdasense/screens/analysis/blocs/evidence_cubit.dart';
import 'package:verdasense/screens/analysis/blocs/recommendation_cubit.dart';
import 'package:verdasense/screens/analysis/blocs/time_assessment_cubit.dart';
import 'package:wound_repository/wound_repository.dart';

const wound = '42';

TimeAssessmentRecord _record() => TimeAssessmentRecord.fromRow({
      'id': 'a-1',
      'wound_id': 42,
      'necrotic_pct': 0,
      'slough_pct': 20,
      'granulation_pct': 80,
      'infection': 'Not infected',
      'moisture': 'Moderate',
      'edge': 'Advancing',
      'notes': '',
      'field_provenance': {
        for (final f in ['necrotic_pct', 'slough_pct', 'granulation_pct', 'infection', 'moisture', 'edge'])
          f: {'source': 'model_confirmed', 'model_value': null},
        'notes': {'source': 'manual_entry', 'model_value': null},
      },
      'created_at': '2026-11-18T10:00:00Z',
    });

class _Repo implements WoundRepository {
  _Repo(this.answer);
  Future<TimeAssessmentRecord?> Function() answer;
  int calls = 0;

  @override
  Future<TimeAssessmentRecord?> getTimeAssessment(String woundId) {
    calls++;
    return answer();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> evidenceBody() => {
      'contract_version': 'verdasense.retrieval.v1',
      'request_id': 'r-1',
      'status': 'complete',
      'evidence_mode': 'citations_only',
      'assessment': {'wound_id': wound, 'values_used': {}},
      'evidence': [
        {'position': 1, 'parent_id': 'P1', 'source_id': 'S1', 'source_title': 'Manual', 'section': 'Exudate', 'location': null},
      ],
      'limitations': ['Research only.'],
      'retrieval': {'delivered_parent_ids': ['P1']},
      'timings_ms': {},
    };

Map<String, dynamic> recBody() => {
      'contract_version': 'verdasense.recommendation.v1',
      'request_id': 'r',
      'status': 'deterministic_only',
      'generated': false,
      'recommendation': {'dressing_categories': [], 'explanation': null, 'cautions': [], 'referral_message': null},
      'evidence': [],
      'limitations': ['disclaimer'],
      'timings_ms': {},
    };

http.Response sse(List<String> stages, {bool withResult = true}) => http.Response(
      [
        for (final s in stages) 'event: $s\ndata: ${jsonEncode({'stage': s})}\n\n',
        if (withResult) 'event: deterministic_only\ndata: ${jsonEncode({'stage': 'deterministic_only', 'result': recBody()})}\n\n',
      ].join(),
      200,
      headers: {'content-type': 'text/event-stream'},
    );

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  group('TimeAssessmentCubit', () {
    test('loaded, none, and error then Try again', () async {
      final repo = _Repo(() async => _record());
      final cubit = TimeAssessmentCubit(woundRepository: repo, woundId: wound);
      addTearDown(cubit.close);
      expect(cubit.state.status, TimeAssessmentStatus.loading);
      await cubit.load();
      expect((cubit.state.status, cubit.state.record?.id), (TimeAssessmentStatus.loaded, 'a-1'));

      repo.answer = () async => null;
      await cubit.load();
      expect(cubit.state.status, TimeAssessmentStatus.none);

      repo.answer = () => throw StateError('offline'); // thrown at once, not as a failed future
      await cubit.load();
      expect(cubit.state.status, TimeAssessmentStatus.error);
      expect(repo.calls, 3);
    });
  });

  group('EvidenceCubit', () {
    test('one request; a second load while one runs is ignored', () async {
      var calls = 0;
      final cubit = EvidenceCubit(
        client: EvidenceClient(
          baseUrl: Uri.parse('https://x.test'),
          accessToken: () async => 't',
          httpClient: MockClient((_) async {
            calls++;
            return http.Response(jsonEncode(evidenceBody()), 200);
          }),
        ),
        woundId: wound,
      );
      addTearDown(cubit.close);
      final first = cubit.load();
      await cubit.load();
      await first;
      expect(calls, 1);
      expect((cubit.state.status, cubit.state.result?.citations.length), (EvidenceStatus.loaded, 1));
    });

    test('failure keeps its kind; Try again sends one new request', () async {
      var calls = 0;
      final cubit = EvidenceCubit(
        client: EvidenceClient(
          baseUrl: Uri.parse('https://x.test'),
          accessToken: () async => calls++ == 0 ? null : 't',
          httpClient: MockClient((_) async => http.Response(jsonEncode(evidenceBody()), 200)),
        ),
        woundId: wound,
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect((cubit.state.status, cubit.state.errorKind), (EvidenceStatus.error, EvidenceErrorKind.notSignedIn));
      await cubit.load();
      expect(cubit.state.status, EvidenceStatus.loaded);
    });
  });

  group('RecommendationCubit', () {
    late List<Map<String, dynamic>> bodies;
    late http.Response Function() respond;
    late RecommendationCubit cubit;

    setUp(() {
      bodies = [];
      respond = () => sse(['assessment_loaded', 'rules_completed']);
      cubit = RecommendationCubit(
        client: RecommendationClient(
          baseUrl: Uri.parse('https://x.test'),
          accessToken: () async => 't',
          httpClient: MockClient((req) async {
            bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
            return respond();
          }),
        ),
        woundId: wound,
      );
    });
    tearDown(() => cubit.close());

    test('stages in order, then the result; not running after', () async {
      final seen = <RecommendationState>[];
      final sub = cubit.stream.listen(seen.add);
      cubit.start();
      await settle();
      await sub.cancel();
      expect(seen.first.running, isTrue);
      expect(cubit.state.stages.map((e) => e.stage), ['assessment_loaded', 'rules_completed']);
      expect((cubit.state.running, cubit.state.result?.status), (false, RecommendationStatus.deterministicOnly));
      expect(bodies, [
        {'wound_id': wound}
      ]);
    });

    test('regenerate keeps the shown result while it runs and sends the flag', () async {
      cubit.start();
      await settle();
      final shown = cubit.state.result;
      cubit.start(regenerate: true);
      expect((cubit.state.running, cubit.state.result), (true, shown));
      await settle();
      expect(bodies.last, {'wound_id': wound, 'regenerate': true});
    });

    test('a stream without a result is an error; Try again is a new request', () async {
      respond = () => sse(['assessment_loaded'], withResult: false);
      cubit.start();
      await settle();
      expect(cubit.state.running, isFalse);
      expect(cubit.state.errorKind, isNotNull);
      expect(bodies.length, 1, reason: 'no automatic reconnect');
      respond = () => sse(const []);
      cubit.start();
      await settle();
      expect(cubit.state.errorKind, isNull);
      expect(cubit.state.result, isNotNull);
      expect(bodies.length, 2);
    });

    test('closing while running emits nothing afterwards', () async {
      cubit.start();
      await cubit.close();
      await settle();
      expect(cubit.isClosed, isTrue);
    });
  });
}
