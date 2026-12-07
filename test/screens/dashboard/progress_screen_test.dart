import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/dashboard/views/dashboard_screen.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';

WoundImageModel _check(String name, DateTime at,
        {int? pixels, double side = 50, double? ppc = 10, String? overlay, String? tissue, String? id}) =>
    WoundImageModel(
      id: id ?? name,
      userId: 'u1',
      imageUrl: '',
      overlayUrl: overlay,
      tissueUrl: tissue,
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
      createdAt: at,
      woundType: 'Leg',
      pixelsPerCm: ppc,
      tissueComposition: pixels == null
          ? null
          : TissueComposition(
              granulationPercent: 60,
              sloughPercent: 30,
              necroticPercent: 10,
              bestK: 3,
              unclassifiedPixels: 0,
              totalPixels: pixels,
            ),
    );

void main() {
  late FakeWoundRepository wounds;
  late DashboardBloc dashboard;
  late AnalysisBloc analysis;

  setUp(() {
    wounds = FakeWoundRepository();
    dashboard = DashboardBloc(woundRepository: wounds);
    analysis = AnalysisBloc(woundRepository: wounds);
  });

  tearDown(() async {
    await wounds.close();
    await dashboard.close();
    await analysis.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpProgress(WidgetTester tester,
      {double width = 393, double height = 1600, double textScale = 1.0}) async {
    tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        BlocProvider.value(value: dashboard),
        BlocProvider.value(value: analysis),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: DashboardScreen(clock: () => DateTime(2026, 11, 15))),
      ),
    ));
    dashboard.add(const DashboardStarted());
    await settle(tester);
  }

  /// Box, box, mask, mask: one method change.
  List<WoundImageModel> mixed() => [
        _check('box1', DateTime(2026, 9, 16), side: 60),
        _check('box2', DateTime(2026, 9, 23), side: 50),
        _check('mask1', DateTime(2026, 10, 14), pixels: 1400),
        _check('mask2', DateTime(2026, 11, 2), pixels: 1200),
      ];

  testWidgets('first load shows loading; error has Try again', (tester) async {
    await pumpProgress(tester);
    expect(find.text('Loading checks…'), findsOneWidget);
    wounds.fail(Exception('offline'));
    await settle(tester);
    expect(find.text("Couldn't load your wounds"), findsOneWidget);
  });

  testWidgets('trend card, chart, AI caption, history newest first with Awaiting review',
      (tester) async {
    wounds.emit(mixed());
    await pumpProgress(tester);
    expect(find.text(DashboardScreen.trendHeading), findsOneWidget);
    expect(find.byType(AreaTrendBadge), findsOneWidget);
    expect(find.byType(MetricValue), findsOneWidget);
    expect(find.text(kAiCaption), findsOneWidget);
    expect(find.text('4 checks'), findsOneWidget);

    final rows = tester.widgetList<CheckListRow>(find.byType(CheckListRow)).toList();
    expect(rows.map((r) => r.capturedAt), [
      DateTime(2026, 11, 2),
      DateTime(2026, 10, 14),
      DateTime(2026, 9, 23),
      DateTime(2026, 9, 16),
    ]);
    expect(rows.every((r) => r.review == ReviewStatus.awaitingReview), isTrue);
    expect(rows[1].delta, isNull, reason: 'first mask check after box checks');
    expect(rows[1].isBaseline, isFalse);
    expect(rows.last.isBaseline, isTrue);

    final chart = tester.widget<WoundSizeChart>(find.byType(WoundSizeChart));
    final dates = chart.points.map((p) => p.date).toList();
    expect(dates, [...dates]..sort(), reason: 'chart oldest → newest');
  });

  group('doctor note (Stage 8)', () {
    testWidgets('the newest check with a note: card after the trend card, before the chart; rows reviewed',
        (tester) async {
      wounds.emit(mixed());
      wounds.emitNotes([
        fakeNote('box1', body: 'Older note, written last.', created: DateTime(2026, 11, 12)),
        fakeNote('mask1', body: 'Healing well.', created: DateTime(2026, 10, 15)),
      ]);
      await pumpProgress(tester);

      final card = tester.widget<DoctorNoteCard>(find.byType(DoctorNoteCard));
      expect(card.noteText, 'Healing well.', reason: 'mask1 is newer than box1');
      expect(card.doctorName, 'Tan Mei Ling');

      final trendY = tester.getTopLeft(find.text(DashboardScreen.trendHeading)).dy;
      final cardY = tester.getTopLeft(find.byType(DoctorNoteCard)).dy;
      final chartY = tester.getTopLeft(find.byType(WoundSizeChart)).dy;
      expect(trendY, lessThan(cardY));
      expect(cardY, lessThan(chartY));

      final rows = tester.widgetList<CheckListRow>(find.byType(CheckListRow)).toList();
      expect(rows.map((r) => r.review), [
        ReviewStatus.awaitingReview, // mask2
        ReviewStatus.reviewed, // mask1
        ReviewStatus.awaitingReview, // box2
        ReviewStatus.reviewed, // box1
      ]);
    });

    testWidgets('no notes: no card, every row awaiting review', (tester) async {
      wounds.emit(mixed());
      await pumpProgress(tester);
      expect(find.byType(DoctorNoteCard), findsNothing);
      final rows = tester.widgetList<CheckListRow>(find.byType(CheckListRow));
      expect(rows.every((r) => r.review == ReviewStatus.awaitingReview), isTrue);
    });

    testWidgets('edited note: author and last-edit date', (tester) async {
      wounds.emit(mixed());
      wounds.emitNotes([
        fakeNote('mask2', editedBy: 'd2', editor: 'Nurul Aina', updated: DateTime(2026, 11, 14)),
      ]);
      await pumpProgress(tester);
      final card = tester.widget<DoctorNoteCard>(find.byType(DoctorNoteCard));
      expect(card.doctorName, 'Tan Mei Ling');
      expect(card.notedAt, DateTime(2026, 11, 14));
      expect(find.textContaining('Nurul'), findsNothing);
    });

    testWidgets('a note written while Progress is open appears in place', (tester) async {
      wounds.emit(mixed());
      await pumpProgress(tester);
      expect(find.byType(DoctorNoteCard), findsNothing);
      wounds.emitNotes([fakeNote('mask2', body: 'New note.')]);
      await settle(tester);
      expect(find.text('New note.'), findsOneWidget);
    });
  });

  testWidgets('each history row is one button, read once', (tester) async {
    final handle = tester.ensureSemantics();
    wounds.emit(mixed());
    await pumpProgress(tester);
    final label = tester.getSemantics(find.byType(CheckListRow).first).label;
    expect('2\u00A0Nov\u00A02026'.allMatches(label), hasLength(1), reason: label);
    handle.dispose();
  });

  testWidgets('tapping an older check opens that check: its own area and images, not the latest',
      (tester) async {
    final newer = _check('new', DateTime(2026, 11, 2), pixels: 900, overlay: 'https://x/new-overlay', tissue: 'https://x/new-tissue')
      // Different tissue values from the older check.
      ..tissueComposition = const TissueComposition(
        granulationPercent: 90,
        sloughPercent: 10,
        necroticPercent: 0,
        bestK: 2,
        unclassifiedPixels: 0,
        totalPixels: 900,
      );
    wounds.emit([
      _check('old', DateTime(2026, 10, 14), pixels: 1400, overlay: 'https://x/old-overlay', tissue: 'https://x/old-tissue'),
      newer,
    ]);
    await pumpProgress(tester);
    await tester.tap(find.byType(CheckListRow).at(1)); // the older check
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Its outline / tissue map are signed on request.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();

    final screen = tester.widget<AnalysisResultsScreen>(find.byType(AnalysisResultsScreen));
    expect(screen.check!.originalImageName, 'old');
    // Its own area: 1400 px ÷ 10² = 14.0 cm² (the latest is 9.0).
    final metric = tester.widget<MetricValue>(
        find.descendant(of: find.byType(AnalysisResultsScreen), matching: find.byType(MetricValue)));
    expect(metric.value, 14.0);
    expect(metric.method, AreaMethod.mask);
    // Its own outline (the default view) ...
    List<String> urls() => tester
        .widgetList<CachedNetworkImage>(
            find.descendant(of: find.byType(AnalysisResultsScreen), matching: find.byType(CachedNetworkImage)))
        .map((i) => i.imageUrl)
        .toList();
    expect(urls(), ['https://x/old-overlay']);
    // ... and its own tissue map and tissue values.
    await tester.tap(find.text('Tissue map'));
    await tester.pump();
    expect(urls(), ['https://x/old-tissue']);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('30%'), findsOneWidget);
    expect(find.text('10%'), findsOneWidget);
    expect(find.text('90%'), findsNothing, reason: "not the latest check's values");
    // Title = wound, subtitle = the check's date; no pull to refresh on the latest.
    expect(find.widgetWithText(AppTopBar, 'Leg'), findsOneWidget);
    expect(find.descendant(of: find.byType(AnalysisResultsScreen), matching: find.byType(RefreshIndicator)),
        findsNothing);
  });

  testWidgets('the Latest tab no longer has the old Progress History section', (tester) async {
    await tester.pumpWidget(BlocProvider.value(
      value: analysis,
      child: MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: AnalysisResultsScreen())),
    ));
    await tester.pump();
    expect(find.text('Progress History'), findsNothing);
  });

  testWidgets('one check: Baseline, single-point chart note', (tester) async {
    wounds.emit([_check('only', DateTime(2026, 10, 14))]);
    await pumpProgress(tester);
    expect(find.text(CheckListRow.baselineLabel), findsOneWidget);
    expect(find.text(WoundSizeChart.oneCheckNote), findsOneWidget);
    expect(find.text('1 check'), findsOneWidget);
  });

  testWidgets('px² wound: chart and MetricValue in px²', (tester) async {
    wounds.emit([
      _check('a', DateTime(2026, 10, 1), ppc: null),
      _check('b', DateTime(2026, 10, 20), ppc: null, side: 40),
    ]);
    await pumpProgress(tester);
    expect(tester.widget<WoundSizeChart>(find.byType(WoundSizeChart)).state, MeasurementState.uncalibrated);
    expect(find.text(MetricValue.noScaleCaption), findsOneWidget);
  });

  testWidgets('refresh keeps the list (no loading view); a failed refresh shows the SnackBar',
      (tester) async {
    wounds.emit(mixed());
    await pumpProgress(tester);
    dashboard.add(const DashboardRefreshRequested());
    await tester.pump();
    expect(find.text('Loading checks…'), findsNothing);
    expect(find.byType(CheckListRow), findsWidgets);
    await settle(tester);

    wounds.fail(Exception('offline'));
    await settle(tester);
    expect(find.byType(CheckListRow), findsWidgets);
    expect(find.text(kRefreshFailedMessage), findsOneWidget);
  });

  testWidgets('pull to refresh waits for the reload', (tester) async {
    wounds.emit(mixed());
    await pumpProgress(tester);
    final before = wounds.getWoundsCalls;
    await tester.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(wounds.getWoundsCalls, greaterThan(before));
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('Tissue: compact rows for checks with data only, newest first, Latest tag, missing line',
      (tester) async {
    wounds.emit(mixed()); // 2 box checks without data, 2 mask checks with data
    await pumpProgress(tester);
    await tester.tap(find.text('Tissue'));
    await tester.pump();
    final rows = tester.widgetList<TissueCompositionBar>(find.byType(TissueCompositionBar)).toList();
    expect(rows, hasLength(2));
    expect(rows.every((r) => r.variant == TissueBarVariant.compact), isTrue);
    expect(rows.first.dateLabel, '2\u00A0Nov', reason: 'newest first');
    expect(rows.first.tag, isNotNull);
    expect(rows.last.tag, isNull);
    expect(find.text(DashboardScreen.missingTissueText(2)), findsOneWidget);
    expect(find.byType(CheckListRow), findsNothing);
  });

  testWidgets('Tissue: no data anywhere shows the calm empty state', (tester) async {
    wounds.emit([_check('a', DateTime(2026, 10, 1)), _check('b', DateTime(2026, 10, 9))]);
    await pumpProgress(tester);
    await tester.tap(find.text('Tissue'));
    await tester.pump();
    expect(find.text(DashboardScreen.noTissueTitle), findsOneWidget);
    expect(find.text(DashboardScreen.noTissueMessage), findsOneWidget);
  });

  testWidgets('Tissue: tapping a row opens that check', (tester) async {
    wounds.emit(mixed());
    await pumpProgress(tester);
    await tester.tap(find.text('Tissue'));
    await tester.pump();
    await tester.tap(find.byType(TissueCompositionBar).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<AnalysisResultsScreen>(find.byType(AnalysisResultsScreen)).check!.originalImageName, 'mask1');
  });

  testWidgets('history is built lazily (90 checks, far fewer rows built)', (tester) async {
    wounds.emit([
      for (var i = 0; i < 90; i++) _check('c$i', DateTime(2026, 1, 1).add(Duration(days: i))),
    ]);
    await pumpProgress(tester, height: 852);
    // Scroll into the history, then count the rows that exist.
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump();
    }
    final built = find.byType(CheckListRow).evaluate().length;
    expect(built, greaterThan(0));
    expect(built, lessThan(30), reason: 'only rows near the viewport are built');
  });

  testWidgets('no overflow at 360pt, text scale 2.0 (mixed runs)', (tester) async {
    wounds.emit(mixed());
    await pumpProgress(tester, width: 360, height: 640, textScale: 2.0);
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 10; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });
}

const String kAiCaption = "Measured by AI. Ask your clinic if you're unsure.";
