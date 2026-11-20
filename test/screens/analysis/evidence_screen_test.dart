// Evidence preview (P3-A): one request per opening, clear states, research
// labelling, citations only, and the entry button only when configured.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verdasense/screens/analysis/views/evidence_screen.dart';
import 'package:verdasense/screens/analysis/widgets/time_assessment_card.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

const wound = '0f8fad5b-d9cb-469f-a165-70867728950e';

Map<String, dynamic> body({bool empty = false}) => {
      'contract_version': 'verdasense.retrieval.v1',
      'request_id': 'r-1',
      'status': empty ? 'insufficient_evidence' : 'complete',
      'evidence_mode': 'citations_only',
      'assessment': {'wound_id': wound, 'values_used': {'moisture': 'High'}},
      'evidence': empty
          ? []
          : [
              {'position': 1, 'parent_id': 'P1', 'source_id': 'S1', 'source_title': 'Wound Care Manual', 'section': 'Exudate management',
               'location': {'page': 12}, 'rerank_rank': 1},
              {'position': 2, 'parent_id': 'P2', 'source_id': 'S2', 'source_title': 'EWMA Wound Bed Preparation', 'section': 'Moisture',
               'location': null, 'rerank_rank': 3},
            ],
      'limitations': ['Research-stage supporting evidence; not a clinically validated dressing recommendation.'],
      'retrieval': {'delivered_parent_ids': ['P1', 'P2']},
      'timings_ms': {'backend_total_ms': 11000.0, 'rerank_ms': 9000.0},
    };

class Backend {
  final requests = <http.Request>[];
  final responses = <Future<http.Response> Function()>[];
  Future<http.Response> handle(http.Request r) {
    requests.add(r);
    return responses.isEmpty ? Future.value(http.Response(jsonEncode(body()), 200)) : responses.removeAt(0)();
  }
}

Future<Backend> pumpScreen(WidgetTester tester, {List<Future<http.Response> Function()>? responses}) async {
  tester.view.physicalSize = const Size(393, 1800) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  final b = Backend()..responses.addAll(responses ?? []);
  final c = EvidenceClient(baseUrl: Uri.parse('https://x.hf.space'), accessToken: () async => 't', httpClient: MockClient(b.handle));
  await tester.pumpWidget(RepositoryProvider<EvidenceClient>.value(
    value: c,
    child: MaterialApp(theme: AppTheme.light(), home: const EvidenceScreen(woundId: wound)),
  ));
  return b;
}

class _Repo implements WoundRepository {
  @override
  Future<TimeAssessmentRecord?> getTimeAssessment(String woundId) async => TimeAssessmentRecord.fromRow({
        'wound_id': woundId, 'necrotic_pct': 0, 'slough_pct': 0, 'granulation_pct': 100, 'infection': 'Not infected',
        'moisture': 'High', 'edge': 'Non-advancing', 'notes': '',
        'field_provenance': {
          for (final k in kTimeFields) k: {'source': k == 'notes' ? 'manual_entry' : 'model_confirmed', 'model_value': null},
        },
      });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('loading, then labelled citations; one request despite rebuilds', (tester) async {
    final done = Completer<http.Response>();
    final b = await pumpScreen(tester, responses: [() => done.future]);
    await tester.pump();
    expect(find.text(EvidenceScreen.loadingTitle), findsOneWidget);
    expect(find.text(EvidenceScreen.banner), findsOneWidget);
    // Rebuilds (e.g. theme/media changes) must not resend.
    tester.view.physicalSize = const Size(400, 1800) * tester.view.devicePixelRatio;
    await tester.pump();
    done.complete(http.Response(jsonEncode(body()), 200));
    await tester.pump();
    await tester.pump();
    expect(find.text('2 sources found'), findsOneWidget);
    expect(find.text('Wound Care Manual'), findsOneWidget);
    expect(find.text('page 12'), findsOneWidget);
    expect(find.textContaining('not a clinically validated'), findsOneWidget);
    expect(b.requests, hasLength(1));
    expect(jsonDecode(b.requests.single.body), {'wound_id': wound});
    expect(tester.takeException(), isNull);
  });

  testWidgets('insufficient evidence says so and invents nothing', (tester) async {
    await pumpScreen(tester, responses: [() async => http.Response(jsonEncode(body(empty: true)), 200)]);
    await tester.pump();
    await tester.pump();
    expect(find.text(EvidenceScreen.insufficientTitle), findsOneWidget);
    expect(find.textContaining('sources found'), findsNothing);
  });

  testWidgets('service not ready -> clear message; Try again sends one new request', (tester) async {
    final b = await pumpScreen(tester, responses: [
      () async => http.Response(jsonEncode({'error': {'code': 'kb_unavailable', 'message': 'not yet'}}), 503),
    ]);
    await tester.pump();
    await tester.pump();
    expect(find.text("The evidence service isn't ready"), findsOneWidget);
    await tester.tap(find.text('Try again'));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(b.requests, hasLength(2));
    expect(find.text('2 sources found'), findsOneWidget);
  });

  testWidgets('every failure kind has approved copy', (tester) async {
    for (final k in EvidenceErrorKind.values) {
      final c = EvidenceScreen.failureCopy(k);
      expect(c.title, isNotEmpty);
      expect(c.message, isNotEmpty);
    }
  });

  testWidgets('history card shows the evidence button only when the client is configured', (tester) async {
    tester.view.physicalSize = const Size(393, 2000) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    Widget card({EvidenceClient? client}) => MultiRepositoryProvider(
          providers: [
            RepositoryProvider<WoundRepository>.value(value: _Repo()),
            if (client != null) RepositoryProvider<EvidenceClient>.value(value: client),
          ],
          child: MaterialApp(
              theme: AppTheme.light(),
              home: const Scaffold(body: SingleChildScrollView(child: TimeAssessmentCard(woundId: wound)))),
        );
    await tester.pumpWidget(card());
    await tester.pump();
    await tester.pump();
    expect(find.byKey(TimeAssessmentCard.evidenceKey), findsNothing);
    final c = EvidenceClient(
        baseUrl: Uri.parse('https://x.hf.space'),
        accessToken: () async => 't',
        httpClient: MockClient((_) async => http.Response(jsonEncode(body()), 200)));
    await tester.pumpWidget(card(client: c));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(TimeAssessmentCard.evidenceKey), findsOneWidget);
    await tester.tap(find.byKey(TimeAssessmentCard.evidenceKey));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(find.text(EvidenceScreen.title), findsOneWidget);
  });
}
