// Recommendation screen (P4-A, P4-C): shows exactly what the backend returned, labels
// non-generated states honestly, shows real backend stages, and keeps backend logic out of the app.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/views/recommendation_screen.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

const wound = '0f8fad5b-d9cb-469f-a165-70867728950e';

Map<String, dynamic> body(String status, {List<Map<String, dynamic>> cats = const [], String? source}) => {
      'contract_version': 'verdasense.recommendation.v1',
      'request_id': 'r',
      'status': status,
      'generated': status == 'complete',
      'recommendation': {
        'dressing_categories': cats,
        'explanation': source == null ? null : 'Explanation text [S1].',
        'explanation_source': source,
        'cautions': ['The assessment records local infection. This needs clinical assessment.'],
        'referral_message': null,
      },
      'evidence': [
        {'ref': 'S1', 'source_id': 'S', 'title': 'Wound Care Manual', 'section': 'Exudate', 'location': {'page': 3}}
      ],
      'limitations': ['disclaimer', 'Status note from the server.'],
      'timings_ms': {'total': 9000.0, 'retrieval': 8000.0},
    };

/// A server-sent-events body: stage events, then the terminal event with the result.
http.Response sse(Map<String, dynamic> result, {List<Map<String, dynamic>> stages = const []}) => http.Response(
    [
      ': open\n\n',
      for (final st in stages) 'event: ${st['stage']}\ndata: ${jsonEncode(st)}\n\n',
      'event: ${result['status']}\ndata: ${jsonEncode({'stage': result['status'], 'result': result})}\n\n',
    ].join(),
    200,
    headers: {'content-type': 'text/event-stream'});

Future<int> pump(WidgetTester tester, Future<http.Response> Function() respond) async {
  tester.view.physicalSize = const Size(393, 2000) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  var calls = 0;
  final client = RecommendationClient(
      baseUrl: Uri.parse('https://x.hf.space'),
      accessToken: () async => 't',
      httpClient: MockClient((_) {
        calls++;
        return respond();
      }));
  await tester.pumpWidget(RepositoryProvider<RecommendationClient>.value(
      value: client, child: MaterialApp(theme: AppTheme.light(), home: const RecommendationScreen(woundId: wound))));
  for (var i = 0; i < 3; i++) {
    await tester.pump();
  }
  return calls;
}

void main() {
  testWidgets('deterministic-only: labelled not generated, no categories, cautions and sources shown', (tester) async {
    final calls = await pump(tester, () async => sse(body('deterministic_only', source: 'deterministic')));
    expect(calls, 1);
    expect(find.text(RecommendationScreen.notGeneratedTitle), findsOneWidget);
    expect(find.byKey(RecommendationScreen.categoriesKey), findsNothing);
    expect(find.text('Rule check (not AI-generated)'), findsOneWidget);
    expect(find.textContaining('local infection'), findsOneWidget);
    expect(find.text('S1  Wound Care Manual'), findsOneWidget);
    expect(find.text(RecommendationScreen.disclaimer), findsOneWidget);
  });

  testWidgets('mock test output is clearly labelled as a test', (tester) async {
    await pump(tester, () async => sse(body('mock_test', cats: [
          {'code': 'FOAM', 'name': 'Foam', 'citation_refs': ['S1']}
        ], source: 'mock')));
    expect(find.text(RecommendationScreen.testTitle), findsOneWidget);
    expect(find.text('Dressing types (TEST)'), findsOneWidget);
    expect(find.text('Test text (not AI-generated)'), findsOneWidget);
  });

  testWidgets('complete: categories with citations and AI-generated label', (tester) async {
    await pump(tester, () async => sse(body('complete', cats: [
          {'code': 'FOAM', 'name': 'Foam (including silicone foam)', 'citation_refs': ['S1']}
        ], source: 'llm')));
    expect(find.byKey(RecommendationScreen.statusKey), findsNothing);
    expect(find.text('• Foam (including silicone foam)  [S1]'), findsOneWidget);
    expect(find.text('AI-generated explanation (research)'), findsOneWidget);
  });

  testWidgets('safety-blocked and unavailable states', (tester) async {
    await pump(tester, () async => sse(body('safety_blocked')));
    expect(find.text(RecommendationScreen.blockedTitle), findsOneWidget);
    expect(find.byKey(RecommendationScreen.explanationKey), findsNothing);
  });

  testWidgets('error with retry', (tester) async {
    var n = 0;
    await pump(tester, () async {
      n++;
      return n == 1
          ? http.Response('{"error":{"code":"retrieval_not_ready","message":"x"}}', 503)
          : sse(body('deterministic_only', source: 'deterministic'));
    });
    expect(find.text("The evidence service isn't ready"), findsOneWidget);
    await tester.tap(find.text('Try again'));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(n, 2);
    expect(find.text(RecommendationScreen.notGeneratedTitle), findsOneWidget);
  });

  testWidgets('P4-C: real stages appear as they arrive, then the validated result replaces them', (tester) async {
    tester.view.physicalSize = const Size(393, 2000) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final ctrl = StreamController<List<int>>();
    String? sentBody;
    final client = RecommendationClient(
        baseUrl: Uri.parse('https://x.hf.space'),
        accessToken: () async => 't',
        httpClient: MockClient.streaming((req, bodyStream) async {
          sentBody = await bodyStream.bytesToString();
          expect(req.url.path, '/v1/research/recommend/stream');
          return http.StreamedResponse(ctrl.stream, 200, headers: {'content-type': 'text/event-stream'});
        }));
    await tester.pumpWidget(RepositoryProvider<RecommendationClient>.value(
        value: client, child: MaterialApp(theme: AppTheme.light(), home: const RecommendationScreen(woundId: wound))));
    await tester.pump();
    void send(String event, Map<String, dynamic> data) => ctrl.add(utf8.encode('event: $event\ndata: ${jsonEncode(data)}\n\n'));
    send('assessment_loaded', {'stage': 'assessment_loaded', 'seq': 1});
    send('rules_completed', {'stage': 'rules_completed', 'seq': 2});
    send('retrieval_started', {'stage': 'retrieval_started', 'seq': 3});
    await tester.pump();
    await tester.pump();
    expect(find.text('Assessment loaded'), findsOneWidget);
    expect(find.text('Retrieving clinical evidence…'), findsOneWidget);
    expect(find.byKey(RecommendationScreen.categoriesKey), findsNothing);
    send('evidence_ready', {'stage': 'evidence_ready', 'seq': 4, 'source_count': 7, 'cached': false});
    send('generation_started', {'stage': 'generation_started', 'seq': 5});
    await tester.pump();
    await tester.pump();
    expect(find.text('Clinical evidence retrieved — 7 sources'), findsOneWidget);
    expect(find.text('Generating dressing recommendation…'), findsOneWidget);
    final result = body('complete', cats: [
      {'code': 'FOAM', 'name': 'Foam (including silicone foam)', 'citation_refs': ['S1']}
    ], source: 'llm');
    send('complete', {'stage': 'complete', 'result': result});
    await ctrl.close();
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(find.byKey(RecommendationScreen.progressKey), findsNothing);
    expect(find.text('• Foam (including silicone foam)  [S1]'), findsOneWidget);
    expect(jsonDecode(sentBody!), {'wound_id': wound}, reason: 'no regenerate flag on a normal opening');
  });

  testWidgets('P4-C: saved recommendation label; Regenerate asks first, then sends regenerate', (tester) async {
    final bodies = <Map<String, dynamic>>[];
    tester.view.physicalSize = const Size(393, 2400) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final saved = body('complete', cats: [
      {'code': 'FOAM', 'name': 'Foam', 'citation_refs': ['S1']}
    ], source: 'llm')
      ..['cache'] = {
        'evidence': 'saved',
        'recommendation': 'saved',
        'saved_at': '2026-11-19T10:00:00Z',
        'saved_versions': 1,
        'regenerate': {'available': true, 'reason': null},
      };
    final client = RecommendationClient(
        baseUrl: Uri.parse('https://x.hf.space'),
        accessToken: () async => 't',
        httpClient: MockClient((req) async {
          bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
          return sse(saved, stages: [
            {'stage': 'assessment_loaded'},
            {'stage': 'cached_result'}
          ]);
        }));
    await tester.pumpWidget(RepositoryProvider<RecommendationClient>.value(
        value: client, child: MaterialApp(theme: AppTheme.light(), home: const RecommendationScreen(woundId: wound))));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(find.byKey(RecommendationScreen.savedKey), findsOneWidget);
    expect(find.textContaining(RecommendationScreen.savedLabel), findsOneWidget);
    await tester.tap(find.byKey(RecommendationScreen.regenerateKey));
    await tester.pumpAndSettle();
    expect(find.text(RecommendationScreen.regenerateTitle), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(bodies.length, 1, reason: 'cancel sends nothing');
    await tester.tap(find.byKey(RecommendationScreen.regenerateKey));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, RecommendationScreen.regenerateLabel).last);
    await tester.pumpAndSettle();
    expect(bodies.length, 2);
    expect(bodies.last, {'wound_id': wound, 'regenerate': true});
  });

  testWidgets('P4-C: Regenerate is disabled with the server reason when generation is off', (tester) async {
    final r = body('deterministic_only', source: 'deterministic')
      ..['cache'] = {
        'evidence': 'saved',
        'recommendation': 'none',
        'regenerate': {'available': false, 'reason': 'Generation is switched off on the server.'},
      };
    final calls = await pump(tester, () async => sse(r));
    expect(calls, 1);
    final button = tester.widget<AppButton>(find.byKey(RecommendationScreen.regenerateKey));
    expect(button.onPressed, isNull);
    expect(find.text('Generation is switched off on the server.'), findsOneWidget);
  });

  testWidgets('P4-C: a stream that ends without a result is an error, retried only on tap', (tester) async {
    var n = 0;
    await pump(tester, () async {
      n++;
      return http.Response('event: assessment_loaded\ndata: {"stage":"assessment_loaded"}\n\n', 200);
    });
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(n, 1);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(n, 1, reason: 'no automatic reconnect');
  });

  testWidgets('P4-C: closing the screen cancels the stream without errors', (tester) async {
    final ctrl = StreamController<List<int>>();
    var cancelled = false;
    ctrl.onCancel = () => cancelled = true;
    final client = RecommendationClient(
        baseUrl: Uri.parse('https://x.hf.space'),
        accessToken: () async => 't',
        httpClient: MockClient.streaming((req, _) async => http.StreamedResponse(ctrl.stream, 200)));
    await tester.pumpWidget(RepositoryProvider<RecommendationClient>.value(
        value: client, child: MaterialApp(theme: AppTheme.light(), home: const RecommendationScreen(woundId: wound))));
    await tester.pump();
    ctrl.add(utf8.encode('event: generation_started\ndata: {"stage":"generation_started"}\n\n'));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(find.text('Generating dressing recommendation…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(cancelled, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('Flutter holds no model, prompt or dressing-rule logic', () {
    final banned = RegExp(r'gpt-|openai|openrouter|anthropic|system prompt|TYPE_[1-8]|HCOL|HGEL|ALGI|HFIB|SILV|IODINE|'
        r'prompt_recommendation|VS_GEN_MODEL', caseSensitive: false);
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (banned.hasMatch(f.readAsStringSync())) hits.add(f.path);
    }
    for (final f in Directory('packages/wound_repository/lib').listSync(recursive: true).whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      if (banned.hasMatch(f.readAsStringSync())) hits.add(f.path);
    }
    expect(hits, isEmpty);
  });
}
