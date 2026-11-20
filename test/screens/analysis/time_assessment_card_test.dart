// The saved T.I.M.E. assessment in history: read from the repository by the
// check's id; older checks without one show nothing.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/analysis/widgets/time_assessment_card.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

TimeAssessmentRecord _record() => TimeAssessmentRecord.fromRow({
      'id': 'a-1',
      'wound_id': 42,
      'necrotic_pct': 0,
      'slough_pct': 12.5,
      'granulation_pct': 87.5,
      'infection': 'Not infected',
      'moisture': 'High',
      'edge': 'Rolled/undermined',
      'notes': 'Itchy since Monday',
      'field_provenance': {
        'necrotic_pct': {'source': 'model_confirmed', 'model_value': 0},
        'slough_pct': {'source': 'manual_correction', 'model_value': 30},
        'granulation_pct': {'source': 'manual_correction', 'model_value': 70},
        'infection': {'source': 'model_confirmed', 'model_value': 'Not infected', 'raw_label': 'Non-Infected'},
        'moisture': {'source': 'manual_correction', 'model_value': 'Moderate', 'raw_label': 'Moderate'},
        'edge': {'source': 'manual_correction', 'model_value': 'Non-advancing', 'raw_label': 'Not Advancing'},
        'notes': {'source': 'manual_entry', 'model_value': null},
      },
      'cv_request_id': 'ana-1',
      'created_at': '2026-11-18T10:00:00Z',
    });

class _Repo implements WoundRepository {
  _Repo(this.result);
  Future<TimeAssessmentRecord?> Function() result;
  final asked = <String>[];

  @override
  Future<TimeAssessmentRecord?> getTimeAssessment(String woundId) {
    asked.add(woundId);
    return result();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<_Repo> _pump(WidgetTester tester, String id, Future<TimeAssessmentRecord?> Function() result) async {
  tester.view.physicalSize = const Size(393, 1600) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  final repo = _Repo(result);
  await tester.pumpWidget(RepositoryProvider<WoundRepository>.value(
    value: repo,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: TimeAssessmentCard(woundId: id))),
    ),
  ));
  await tester.pump();
  await tester.pump();
  return repo;
}

/// [text] is shown inside the row with key [k] (value, source or notes).
Finder _in(Key k, String text) => find.descendant(of: find.byKey(k), matching: find.text(text));

void main() {
  testWidgets('shows the stored values, notes and where each came from', (tester) async {
    final repo = await _pump(tester, '42', () async => _record());
    expect(repo.asked, ['42']);
    expect(_in(TimeAssessmentCard.valueKey('necrotic_pct'), '0%'), findsOneWidget);
    expect(_in(TimeAssessmentCard.valueKey('slough_pct'), '12.5%'), findsOneWidget);
    expect(_in(TimeAssessmentCard.valueKey('edge'), 'Rolled/undermined'), findsOneWidget);
    expect(_in(TimeAssessmentCard.valueKey('notes'), 'Itchy since Monday'), findsOneWidget);
    expect(_in(TimeAssessmentCard.valueKey('necrotic_pct'), 'AI, confirmed by you'), findsOneWidget);
    expect(_in(TimeAssessmentCard.valueKey('moisture'), 'Changed by you (AI suggested Moderate)'), findsOneWidget);
    expect(_in(TimeAssessmentCard.valueKey('slough_pct'), 'Changed by you (AI suggested 30%)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a check without an assessment shows no card and invents nothing', (tester) async {
    await _pump(tester, '41', () async => null);
    expect(find.text(TimeAssessmentCard.heading), findsNothing);
    expect(find.byKey(TimeAssessmentCard.valueKey('necrotic_pct')), findsNothing);
  });

  testWidgets('nothing is shown while loading', (tester) async {
    final pending = Completer<TimeAssessmentRecord?>();
    await _pump(tester, '42', () => pending.future);
    expect(find.text(TimeAssessmentCard.heading), findsNothing);
    pending.complete(_record());
    await tester.pump();
    await tester.pump();
    expect(find.text(TimeAssessmentCard.heading), findsOneWidget);
  });

  testWidgets('a load error offers Try again, which reads again', (tester) async {
    var calls = 0;
    final repo = await _pump(tester, '42', () async {
      calls++;
      if (calls == 1) throw StateError('offline');
      return _record();
    });
    expect(find.text(TimeAssessmentCard.loadFailed), findsOneWidget);
    await tester.tap(find.text(TimeAssessmentCard.retryLabel));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(repo.asked, ['42', '42']);
    expect(_in(TimeAssessmentCard.valueKey('moisture'), 'High'), findsOneWidget);
  });
}
