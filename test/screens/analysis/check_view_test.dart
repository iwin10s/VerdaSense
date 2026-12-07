import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/analysis/widgets/time_assessment_card.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';

WoundImageModel _check(String name, DateTime at,
        {int? pixels, String? overlay, String? tissue, double side = 50, double ppc = 10, String? id}) =>
    WoundImageModel(
      id: id,
      userId: 'u1',
      imageUrl: 'https://x/$name-photo',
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
              granulationPercent: 71.6,
              sloughPercent: 23.1,
              necroticPercent: 5.3,
              bestK: 3,
              unclassifiedPixels: 0,
              totalPixels: pixels,
            ),
    );

void main() {
  late FakeWoundRepository wounds;
  late DashboardBloc dashboard;
  late AnalysisBloc analysis;
  final now = DateTime(2026, 11, 15);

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

  Future<void> pump(WidgetTester tester, Widget body, {double width = 393, double textScale = 1.0}) async {
    tester.view.physicalSize = Size(width, 1600) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    // Load the lists first, so no real async time runs once images are on
    // screen (the image cache plugin isn't available in tests).
    dashboard.add(const DashboardStarted());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpWidget(MultiBlocProvider(
      providers: [BlocProvider.value(value: dashboard), BlocProvider.value(value: analysis)],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: body),
      ),
    ));
    await tester.pump();
    // The shown check's outline / tissue map are signed on request.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }

  // The list builds lazily: scroll to its end so its last items exist.
  Future<void> toEnd(WidgetTester tester) async {
    await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    await tester.pump();
  }

  List<String> shownUrls(WidgetTester tester) =>
      tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).map((i) => i.imageUrl).toList();

  testWidgets('defaults to Outline; switching views shows that check\'s own image and cache key', (tester) async {
    final c = _check('a', DateTime(2026, 11, 2), pixels: 1200, overlay: 'https://x/a-outline', tissue: 'https://x/a-tissue');
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    expect(shownUrls(tester), ['https://x/a-outline']);
    expect(tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).cacheKey, 'u1/a#overlay');
    await tester.tap(find.text('Photo'));
    await tester.pump();
    expect(shownUrls(tester), ['https://x/a-photo']);
    await tester.tap(find.text('Tissue map'));
    await tester.pump();
    expect(shownUrls(tester), ['https://x/a-tissue']);
    expect(tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).cacheKey, 'u1/a#tissue');
  });

  testWidgets('T.I.M.E. card only when the CV API is configured and the check has an id', (tester) async {
    final c = WoundImageModel(
      id: '42',
      userId: 'u1',
      imageUrl: 'https://x/a-photo',
      originalImageName: 'a',
      boxes: const [],
      createdAt: DateTime(2026, 11, 2),
      woundType: 'Leg',
    );
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    await toEnd(tester);
    expect(find.byType(TimeAssessmentCard), findsNothing);

    final cv = CvAnalysisClient(baseUrl: Uri.parse('http://cv.test'), accessToken: () async => null);
    addTearDown(cv.close);
    await pump(
      tester,
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<WoundRepository>.value(value: wounds),
          RepositoryProvider<CvAnalysisClient>.value(value: cv),
        ],
        child: AnalysisResultsScreen(check: c, clock: () => now),
      ),
    );
    await toEnd(tester);
    expect(find.byType(TimeAssessmentCard), findsOneWidget);
  });

  testWidgets('missing images: Photo by default; Outline and Tissue map unavailable', (tester) async {
    final handle = tester.ensureSemantics();
    final c = _check('a', DateTime(2026, 11, 2));
    wounds.withOverlay = {}; // no outline file in storage
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    expect(shownUrls(tester), ['https://x/a-photo']);
    expect(find.bySemanticsLabel(RegExp(r'^Outline, tab 2 of 3, unavailable')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Tissue map, tab 3 of 3, unavailable')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('tissue map with data: bar and percentages summing to 100', (tester) async {
    final c = _check('a', DateTime(2026, 11, 2), pixels: 1200, overlay: 'https://x/o', tissue: 'https://x/t');
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    await tester.tap(find.text('Tissue map'));
    await tester.pump();
    expect(find.byType(TissueCompositionBar), findsOneWidget);
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('23%'), findsOneWidget);
    expect(find.text('5%'), findsOneWidget);
  });

  testWidgets('tissue map without data: the map key (no %) and a neutral note', (tester) async {
    final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o', tissue: 'https://x/t');
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    await tester.tap(find.text('Tissue map'));
    await tester.pump();
    expect(find.text('Slough (yellow, soft)'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.text(TissueCompositionBar.notAvailableText), findsOneWidget);
  });

  testWidgets('area and change since the previous same-method check; none after a method change', (tester) async {
    final a = _check('a', DateTime(2026, 10, 7), pixels: 1400);
    final b = _check('b', DateTime(2026, 11, 2), pixels: 1200);
    wounds.emit([a, b]);
    await pump(tester, AnalysisResultsScreen(check: b, clock: () => now));
    final metric = tester.widget<MetricValue>(find.byType(MetricValue));
    expect((metric.value, metric.method), (12.0, AreaMethod.mask));
    final chip = tester.widget<AreaDeltaChip>(find.byType(AreaDeltaChip));
    expect(chip.delta, closeTo(-2, 1e-9));
    expect(chip.suffix, 'since 7 Oct');

    final boxOnly = _check('c', DateTime(2026, 9, 1));
    final mask = _check('d', DateTime(2026, 9, 20), pixels: 900);
    wounds.emit([boxOnly, mask]);
    await pump(tester, AnalysisResultsScreen(check: mask, clock: () => now));
    expect(find.byType(AreaDeltaChip), findsNothing, reason: 'first check after a method change');
  });

  testWidgets('Awaiting review, AI caption; no dressing or doctor-note sections', (tester) async {
    final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o');
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    expect(tester.widget<ReviewChip>(find.byType(ReviewChip)).status, ReviewStatus.awaitingReview);
    expect(find.text("Measured by AI. Ask your clinic if you're unsure."), findsOneWidget);
    expect(find.textContaining('Dressing'), findsNothing);
    expect(find.textContaining("Doctor's"), findsNothing);
    expect(find.byType(DoctorNoteCard), findsNothing);
  });

  group('doctor note (Stage 8)', () {
    const caption = "Measured by AI. Ask your clinic if you're unsure.";

    testWidgets('a note on this check: Reviewed · Dr. <author>, and the card above the AI caption',
        (tester) async {
      final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o', id: '7');
      wounds.emit([c]);
      wounds.emitNotes([fakeNote('7', body: 'Healing well. Keep it dry.')]);
      await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));

      final chip = tester.widget<ReviewChip>(find.byType(ReviewChip).first);
      expect(chip.status, ReviewStatus.reviewed);
      expect(chip.label, 'Reviewed · Dr. Tan Mei Ling');

      final card = tester.widget<DoctorNoteCard>(find.byType(DoctorNoteCard));
      expect(card.noteText, 'Healing well. Keep it dry.');
      expect(card.doctorName, 'Tan Mei Ling');
      expect(find.text('Healing well. Keep it dry.'), findsOneWidget);

      await toEnd(tester);
      expect(
        tester.getTopLeft(find.byType(DoctorNoteCard)).dy,
        lessThan(tester.getTopLeft(find.text(caption)).dy),
      );
    });

    testWidgets('edited by another doctor: still the author, dated by the last edit', (tester) async {
      final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o', id: '7');
      wounds.emit([c]);
      wounds.emitNotes([
        fakeNote('7',
            editedBy: 'd2',
            editor: 'Nurul Aina',
            created: DateTime(2026, 11, 3),
            updated: DateTime(2026, 11, 9)),
      ]);
      await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));

      final card = tester.widget<DoctorNoteCard>(find.byType(DoctorNoteCard));
      expect(card.doctorName, 'Tan Mei Ling');
      expect(card.notedAt, DateTime(2026, 11, 9));
      expect(find.textContaining('Nurul'), findsNothing);
      expect(tester.widget<ReviewChip>(find.byType(ReviewChip).first).label, 'Reviewed · Dr. Tan Mei Ling');
    });

    testWidgets('a note without a readable doctor name: "Reviewed", byline date only', (tester) async {
      final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o', id: '7');
      wounds.emit([c]);
      wounds.emitNotes([fakeNote('7', author: null)]);
      await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));

      expect(tester.widget<ReviewChip>(find.byType(ReviewChip).first).label, 'Reviewed');
      expect(find.textContaining('Dr.'), findsNothing);
      expect(find.byType(DoctorNoteCard), findsOneWidget);
    });

    testWidgets('a note on another check only: Awaiting review, no card', (tester) async {
      final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o', id: '7');
      final other = _check('b', DateTime(2026, 10, 2), overlay: 'https://x/o2', id: '8');
      wounds.emit([other, c]);
      wounds.emitNotes([fakeNote('8')]);
      await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));

      expect(tester.widget<ReviewChip>(find.byType(ReviewChip)).status, ReviewStatus.awaitingReview);
      expect(find.byType(DoctorNoteCard), findsNothing);
    });

    testWidgets('no overflow with a long note at 360pt, text scale 2.0', (tester) async {
      final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o', id: '7');
      wounds.emit([c]);
      wounds.emitNotes([fakeNote('7', body: List.filled(40, 'Keep the dressing dry and clean.').join(' '))]);
      await pump(tester, AnalysisResultsScreen(check: c, clock: () => now), width: 360, textScale: 2.0);
      await toEnd(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Show more'), findsOneWidget);
    });
  });

  testWidgets('"Try again" reloads both lists (fresh signed links)', (tester) async {
    final c = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/o')..imageUrl = '';
    wounds.emit([c]);
    await pump(tester, AnalysisResultsScreen(check: c, clock: () => now));
    final before = wounds.getWoundsCalls;
    final frame = tester.widget<WoundImageFrame>(find.byType(WoundImageFrame));
    frame.onRetry!();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    expect(wounds.getWoundsCalls, greaterThanOrEqualTo(before + 2), reason: 'Analysis and Dashboard reload');
  });

  testWidgets('Latest mode: shows the latest check for the selected wound, with pull to refresh', (tester) async {
    // Newest first, as the repository orders them.
    wounds.emit([
      _check('new', DateTime(2026, 11, 2), pixels: 1200),
      _check('old', DateTime(2026, 10, 7), pixels: 1400),
    ]);
    analysis
      ..add(const AnalysisSiteSelected('Leg'))
      ..add(const AnalysisStarted());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await pump(tester, AnalysisResultsScreen(clock: () => now));
    expect(tester.widget<MetricValue>(find.byType(MetricValue)).value, 12.0);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('no overflow at 360pt, text scale 2.0 (tissue map view)', (tester) async {
    final a = _check('a', DateTime(2026, 10, 7), pixels: 1400);
    final b = _check('b', DateTime(2026, 11, 2), pixels: 1200, overlay: 'https://x/o', tissue: 'https://x/t');
    wounds.emit([a, b]);
    await pump(tester, AnalysisResultsScreen(check: b, clock: () => now), width: 360, textScale: 2.0);
    await tester.tap(find.text('Tissue map'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('signs only the shown check\'s outline and tissue map, once; loading look until then', (tester) async {
    final a = _check('a', DateTime(2026, 11, 2), overlay: 'https://x/a-outline', tissue: 'https://x/a-tissue');
    final b = _check('b', DateTime(2026, 11, 9), overlay: 'https://x/b-outline', tissue: 'https://x/b-tissue');
    wounds.emit([a, b]);
    dashboard.add(const DashboardStarted());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpWidget(MultiBlocProvider(
      providers: [BlocProvider.value(value: dashboard), BlocProvider.value(value: analysis)],
      child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: AnalysisResultsScreen(check: a, clock: () => now))),
    ));
    await tester.pump();
    expect(tester.widget<WoundImageFrame>(find.byType(WoundImageFrame)).isLoading, isTrue);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(tester.widget<WoundImageFrame>(find.byType(WoundImageFrame)).isLoading, isFalse);
    expect(shownUrls(tester), ['https://x/a-outline']);
    expect(wounds.signLayersCalls.single.names, ['a'], reason: 'only the check shown');
    expect(wounds.signLayersCalls.single.layers, {WoundLayer.outline, WoundLayer.tissueMap});
    // Rebuilds don't sign again.
    await tester.tap(find.text('Tissue map'));
    await tester.pump();
    expect(wounds.signLayersCalls, hasLength(1));
  });
}
