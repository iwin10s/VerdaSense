import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/views/comparison_results_screen.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/comparison/widgets/comparison_change.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';

WoundImageModel _check(String name, DateTime at, {int? pixels, double side = 50}) => WoundImageModel(
      userId: 'u1',
      imageUrl: '',
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
      createdAt: at,
      woundType: 'Leg',
      pixelsPerCm: 10,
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

WoundComparisonModel _comparison(String a, String b, DateTime da, DateTime db) => WoundComparisonModel(
      id: '$a-$b',
      userId: 'u1',
      woundAImageName: a,
      woundBImageName: b,
      previousDate: da,
      currentDate: db,
      sizeChangePct: -17.7,
      overlayPath: null,
      createdAt: db,
    );

void main() {
  group('comparisonChange / title', () {
    test('same method: change and percent of the earlier area', () {
      final c = comparisonChange(
        _check('a', DateTime(2026, 9, 16), pixels: 2600),
        _check('b', DateTime(2026, 10, 14), pixels: 1840),
      )!;
      expect(c.delta, closeTo(-7.6, 1e-9));
      expect(c.percent, closeTo(-29.23, 0.01));
      expect(c.approximate, isFalse);
    });
    test('different methods: no change', () {
      expect(comparisonChange(_check('a', DateTime(2026, 9, 16)), _check('b', DateTime(2026, 10, 14), pixels: 1840)), isNull);
    });
    test('title: the year once when both share it', () {
      expect(comparisonTitle(DateTime(2026, 9, 16), DateTime(2026, 10, 14)), '16 Sep vs 14 Oct 2026');
      expect(comparisonTitle(DateTime(2025, 12, 30), DateTime(2026, 1, 4)), '30 Dec 2025 vs 4 Jan 2026');
    });
  });

  group('overlay colours (C3)', () {
    // 6×6 masks: A covers columns 0–3, B covers columns 2–5 (overlap 2–3).
    ByteData mask(bool Function(int x) inMask) {
      final b = Uint8List(6 * 6 * 4);
      for (var y = 0; y < 6; y++) {
        for (var x = 0; x < 6; x++) {
          final i = (y * 6 + x) * 4;
          final v = inMask(x) ? 255 : 0;
          b[i] = b[i + 1] = b[i + 2] = v;
          b[i + 3] = 255;
        }
      }
      return b.buffer.asByteData();
    }

    List<int> rgbAt(Uint8List out, int x, int y) {
      final i = (y * 6 + x) * 4;
      return [out[i], out[i + 1], out[i + 2]];
    }

    List<int> rgb(Color c) => [(c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round()];

    test('earlier only = primary, later only = slate, both = the mix (no green / red)', () async {
      final result = await processComparisonTask(
        OverlayTaskData(mask((x) => x <= 3), mask((x) => x >= 2), 6, 6),
      );
      final out = result.rawOverlayBytes;
      expect(rgbAt(out, 0, 2), rgb(AppColors.compareEarlier));
      expect(rgbAt(out, 5, 2), rgb(AppColors.compareLater));
      // Overlap interior (not on either mask's edge at row 2, column 2–3 are
      // inner for one mask but edge for the other); find any "both" pixel.
      final colours = {for (var y = 1; y < 5; y++) for (var x = 2; x <= 3; x++) rgbAt(out, x, y).join(',')};
      expect(colours.every((c) => c != '0,255,0' && c != '255,0,0'), isTrue, reason: 'old green / red gone');
    });

    test('the overlap is striped (two alphas) when it has an inside', () async {
      // Both masks are the same 6-wide block: everything is overlap.
      final result = await processComparisonTask(OverlayTaskData(mask((_) => true), mask((_) => true), 6, 6));
      final out = result.rawOverlayBytes;
      final insideAlphas = {
        for (var y = 1; y < 5; y++)
          for (var x = 1; x < 5; x++) out[(y * 6 + x) * 4 + 3],
      };
      expect(insideAlphas.length, greaterThan(1), reason: 'stripes: a non-colour cue');
      expect(rgbAt(out, 2, 2), rgb(AppColors.compareBoth));
    });
  });

  test('later-only fill is dotted (two alphas); earlier-only is plain (one alpha)', () async {
    // 12×12: A = left half only, B = right half only; no overlap.
    ByteData half(bool left) {
      final b = Uint8List(12 * 12 * 4);
      for (var y = 0; y < 12; y++) {
        for (var x = 0; x < 12; x++) {
          final i = (y * 12 + x) * 4;
          final v = (left ? x < 6 : x >= 6) ? 255 : 0;
          b[i] = b[i + 1] = b[i + 2] = v;
          b[i + 3] = 255;
        }
      }
      return b.buffer.asByteData();
    }

    final out = (await processComparisonTask(OverlayTaskData(half(true), half(false), 12, 12))).rawOverlayBytes;
    Set<int> alphas(int x0, int x1) => {
          for (var y = 2; y < 10; y++)
            for (var x = x0; x < x1; x++) out[(y * 12 + x) * 4 + 3],
        };
    expect(alphas(1, 5).length, 1, reason: 'earlier only: plain fill');
    expect(alphas(7, 11).length, greaterThan(1), reason: 'later only: dots, a non-colour cue');
  });

  test('picker list: one batch request for the site, keeps order, drops checks without an outline', () async {
    final repo = FakeWoundRepository()..withOverlay = {'l1', 'l3'};
    repo.emit([
      _check('l1', DateTime(2026, 9, 1)),
      _check('l2', DateTime(2026, 9, 2)),
      _check('l3', DateTime(2026, 9, 3)),
    ]);
    final bloc = ComparisonBloc(woundRepository: repo)..add(const ComparisonStarted(woundType: 'Leg'));
    final state = await bloc.stream.firstWhere((s) => s.availableWounds.isNotEmpty);
    expect(state.availableWounds.map((w) => w.originalImageName), ['l1', 'l3'], reason: 'l2 has no outline file');
    expect(repo.signLayersCalls, hasLength(1), reason: 'one request, not one per check');
    expect(repo.signLayersCalls.single.layers, {WoundLayer.outline});
    await repo.close();
    await bloc.close();
  });

  test('picker list: a failed batch request offers nothing (no crash)', () async {
    final repo = FakeWoundRepository()..signLayersError = Exception('offline');
    repo.emit([_check('l1', DateTime(2026, 9, 1))]);
    final bloc = ComparisonBloc(woundRepository: repo)..add(const ComparisonStarted(woundType: 'Leg'));
    final state = await bloc.stream.firstWhere((s) => s.status == ComparisonStatus.success);
    expect(state.availableWounds, isEmpty);
    await repo.close();
    await bloc.close();
  });

  test('running a comparison signs just the two checks (outline, tissue map, mask), oldest first', () async {
    final repo = FakeWoundRepository();
    final older = _check('c1', DateTime(2026, 9, 1));
    final newer = _check('c2', DateTime(2026, 9, 8));
    repo.emit([older, newer, _check('c3', DateTime(2026, 9, 15))]);
    final bloc = ComparisonBloc(woundRepository: repo)..add(const ComparisonStarted(woundType: 'Leg'));
    await bloc.stream.firstWhere((s) => s.availableWounds.isNotEmpty);
    bloc
      ..add(ComparisonWoundASelected(newer))
      ..add(ComparisonWoundBSelected(older))
      ..add(const ComparisonCompareRequested());
    // The fake mask links can't be downloaded, so the run then fails; the
    // signing request is what this checks.
    await bloc.stream
        .firstWhere((s) => s.status == ComparisonStatus.failure || s.comparisonDate != null)
        .timeout(const Duration(seconds: 5));
    final call = repo.signLayersCalls.last;
    expect(call.names, ['c1', 'c2']);
    expect(call.layers, {WoundLayer.outline, WoundLayer.tissueMap, WoundLayer.mask});
    await repo.close();
    await bloc.close();
  });

  test('ComparisonWoundsRefreshed uses the same one-request outline rule', () async {
    final repo = FakeWoundRepository()..withOverlay = {'l1'};
    repo.emit([_check('l1', DateTime(2026, 9, 1)), _check('l2', DateTime(2026, 9, 2))]);
    final bloc = ComparisonBloc(woundRepository: repo)..add(const ComparisonStarted(woundType: 'Leg'));
    await bloc.stream.firstWhere((s) => s.availableWounds.isNotEmpty);
    final before = repo.signLayersCalls.length;
    bloc.add(const ComparisonWoundsRefreshed());
    await pumpEventQueue();
    expect(bloc.state.availableWounds.map((w) => w.originalImageName), ['l1']);
    expect(repo.signLayersCalls.length, before + 1);
    await repo.close();
    await bloc.close();
  });

  group('screens', () {
    late FakeWoundRepository repo;
    late DashboardBloc dashboard;

    setUp(() {
      repo = FakeWoundRepository();
      dashboard = DashboardBloc(woundRepository: repo);
    });
    tearDown(() async {
      await repo.close();
      await dashboard.close();
    });

    Future<ComparisonBloc> openResult(WidgetTester tester, List<WoundImageModel> checks) async {
      repo.emit(checks);
      final bloc = ComparisonBloc(woundRepository: repo)
        ..add(ComparisonLoadFromHistory(_comparison(checks[0].originalImageName, checks[1].originalImageName,
            checks[0].createdAt!, checks[1].createdAt!)));
      // Close the fake's streams first: ComparisonBloc.close waits for them.
      addTearDown(() async {
        await repo.close();
        await bloc.close();
      });
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      tester.view.physicalSize = const Size(393, 2400) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(MultiBlocProvider(
        providers: [BlocProvider.value(value: bloc), BlocProvider.value(value: dashboard)],
        child: MaterialApp(theme: AppTheme.light(), home: const ComparisonResultsScreen()),
      ));
      await tester.pump();
      return bloc;
    }

    testWidgets('same method: areas, change in cm² and %, no stored pixel ratio, captions, legend', (tester) async {
      await openResult(tester, [
        _check('a', DateTime(2026, 9, 16), pixels: 2600),
        _check('b', DateTime(2026, 10, 14), pixels: 1840),
      ]);
      expect(find.widgetWithText(AppTopBar, '16 Sep vs 14 Oct 2026'), findsOneWidget);
      final chips = tester.widgetList<AreaDeltaChip>(find.byType(AreaDeltaChip)).toList();
      expect(chips.map((c) => c.unit), [DeltaUnit.cm2, DeltaUnit.percent]);
      expect(chips.first.delta, closeTo(-7.6, 1e-9));
      expect(find.textContaining('17.7'), findsNothing, reason: 'stored sizeChangePct not shown');
      expect(find.text('Earlier check only'), findsOneWidget);
      expect(find.text('Later check only (dotted)'), findsOneWidget);
      expect(find.text('Both (striped)'), findsOneWidget);
      expect(find.text(ComparisonResultsScreen.overlayCaption), findsOneWidget);
      expect(find.text(ComparisonResultsScreen.footerCaption), findsOneWidget);
      expect(find.textContaining('Healed'), findsNothing);
      expect(find.textContaining('Remaining'), findsNothing);
    });

    testWidgets('different methods: both areas, the explanation, no change', (tester) async {
      await openResult(tester, [
        _check('a', DateTime(2026, 9, 16)),
        _check('b', DateTime(2026, 10, 14), pixels: 1840),
      ]);
      expect(find.byType(AreaDeltaChip), findsNothing);
      expect(find.text(kMeasuredDifferentlyText), findsOneWidget);
    });

    testWidgets('tissue section: one check with data shows its bar; the other "not available"', (tester) async {
      await openResult(tester, [
        _check('a', DateTime(2026, 9, 16)),
        _check('b', DateTime(2026, 10, 14), pixels: 1840),
      ]);
      final bars = tester.widgetList<TissueCompositionBar>(find.byType(TissueCompositionBar)).toList();
      expect(bars.map((b) => b.state), [TissueDataState.notAvailable, TissueDataState.normal]);
    });

    testWidgets('tissue section hidden when neither check has tissue data or a map', (tester) async {
      await openResult(tester, [_check('a', DateTime(2026, 9, 16)), _check('b', DateTime(2026, 10, 14))]);
      expect(find.byType(TissueCompositionBar), findsNothing);
    });

    testWidgets('no masks: the overlay is "not available", not an error', (tester) async {
      await openResult(tester, [_check('a', DateTime(2026, 9, 16)), _check('b', DateTime(2026, 10, 14))]);
      expect(find.textContaining("isn't available for these checks"), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('no overflow at 360pt, text scale 2.0', (tester) async {
      repo.emit([
        _check('a', DateTime(2026, 9, 16), pixels: 2600),
        _check('b', DateTime(2026, 10, 14), pixels: 1840),
      ]);
      final bloc = ComparisonBloc(woundRepository: repo)
        ..add(ComparisonLoadFromHistory(_comparison('a', 'b', DateTime(2026, 9, 16), DateTime(2026, 10, 14))));
      // Close the fake's streams first: ComparisonBloc.close waits for them.
      addTearDown(() async {
        await repo.close();
        await bloc.close();
      });
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      tester.view.physicalSize = const Size(360, 700) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(MultiBlocProvider(
        providers: [BlocProvider.value(value: bloc), BlocProvider.value(value: dashboard)],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: const ComparisonResultsScreen(),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('picker: a box check and a mask check show the "measured differently" note', (tester) async {
      final a = _check('a', DateTime(2026, 9, 16));
      final b = _check('b', DateTime(2026, 10, 14), pixels: 1840);
      // Only the A / B selection matters here: no ComparisonStarted, so no
      // repository streams are opened.
      final bloc = ComparisonBloc(woundRepository: repo);
      addTearDown(bloc.close);
      bloc
        ..add(ComparisonWoundASelected(a))
        ..add(ComparisonWoundBSelected(b));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpWidget(MultiBlocProvider(
        providers: [BlocProvider.value(value: bloc), BlocProvider.value(value: dashboard)],
        child: MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: ComparePicker())),
      ));
      await tester.pump();
      expect(find.text(kMeasuredDifferentlyText), findsOneWidget);
    });
  });
}
