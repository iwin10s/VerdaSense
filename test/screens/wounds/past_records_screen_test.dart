import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/wounds/blocs/past_records_bloc.dart';
import 'package:verdasense/screens/wounds/views/past_records_screen.dart';
import 'package:verdasense/screens/wounds/widgets/wound_site_list_card.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/screens/home/wound_sites.dart';

import '../../support/fake_wound_repository.dart';

/// AppButton draws its label with Text.rich, so match on the label.
Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

WoundImageModel _check(String name,
        {String? site, DateTime? at, double? ppc, double side = 10}) =>
    WoundImageModel(
      userId: 'u1',
      // Empty: no real image load (the cache plugin isn't available in tests).
      imageUrl: '',
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
      createdAt: at,
      woundType: site,
      pixelsPerCm: ppc,
    );

void main() {
  late FakeWoundRepository wounds;
  late PastRecordsBloc bloc;

  setUp(() {
    wounds = FakeWoundRepository();
    bloc = PastRecordsBloc(woundRepository: wounds);
  });

  tearDown(() async {
    await wounds.close();
    await bloc.close();
  });

  // The bloc's streams need real async time (the widget test clock is fake).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpWounds(
    WidgetTester tester, {
    double width = 393,
    double height = 1600,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(body: PastRecordsScreen()),
        ),
      ),
    );
    bloc.add(const PastRecordsStarted());
    await settle(tester);
  }

  testWidgets('first load shows the loading state', (tester) async {
    await pumpWounds(tester);
    expect(find.text('Loading your wounds…'), findsOneWidget);
  });

  testWidgets('empty: "No wounds yet" with "New wound check"', (tester) async {
    await pumpWounds(tester);
    wounds.emit(const []);
    await settle(tester);
    expect(find.text('No wounds yet'), findsOneWidget);
    expect(_button('New wound check'), findsOneWidget);
  });

  testWidgets('error with no list: calm message; "Try again" re-subscribes', (tester) async {
    await pumpWounds(tester);
    wounds.fail(Exception('socket closed'));
    await settle(tester);
    expect(find.text("Couldn't load your wounds"), findsOneWidget);
    expect(find.textContaining('socket'), findsNothing);

    final before = wounds.getWoundsCalls;
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14), ppc: 10)]);
    await tester.tap(_button('Try again'));
    await settle(tester);
    expect(wounds.getWoundsCalls, before + 1);
    expect(find.byType(WoundSiteListCard), findsOneWidget);
  });

  testWidgets('list: "Your wounds (n)", newest first, area values and "Unnamed wound"',
      (tester) async {
    await pumpWounds(tester);
    wounds.emit([
      _check('b.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14), ppc: 10, side: 40),
      _check('c.jpg', at: DateTime.utc(2026, 10, 20), side: 20),
      _check('d.jpg', site: 'Head', at: DateTime.utc(2026, 9, 3), ppc: 10, side: 0),
    ]);
    await settle(tester);
    expect(tester.widget<SectionHeader>(find.byType(SectionHeader)).title, 'Your wounds (3)');
    expect(find.text('YOUR WOUNDS (3)'), findsOneWidget, reason: 'overline style');
    final titles = tester
        .widgetList<ListRow>(find.byType(ListRow))
        .map((r) => r.title)
        .toList();
    expect(titles, ['Unnamed wound', 'Left leg', 'Head']);
    // No tissue data: box areas, shown "approx." (T-c, decision AL).
    expect(find.text('approx. 400 px²'), findsOneWidget);
    expect(find.text('approx. 16.0 cm²'), findsOneWidget);
    expect(find.text('Default Wound'), findsNothing);
  });

  testWidgets('"Latest check" is hidden when the check has no date', (tester) async {
    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Arm')]);
    await settle(tester);
    expect(find.textContaining('Latest check'), findsNothing);
    expect(tester.widget<ListRow>(find.byType(ListRow)).subtitle, isNull);
  });

  testWidgets('a UTC created_at shows the local date, as Home does', (tester) async {
    // Parsed exactly like the repository does (timestamptz → "+00:00").
    final entity = WoundImageEntity.fromDocument({
      'user_id': 'u1',
      'image_url': 'a.jpg',
      'bounding_boxes': const [],
      'wound_type': 'Left leg',
      'created_at': '2026-10-14T20:30:00+00:00',
    });
    expect(entity.createdAt, DateTime.utc(2026, 10, 14, 20, 30));
    expect(entity.createdAt!.isUtc, isTrue);

    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: entity.createdAt)]);
    await settle(tester);
    final local = DateTime.utc(2026, 10, 14, 20, 30).toLocal();
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final expected = 'Latest check: ${local.day}\u00A0${months[local.month - 1]}\u00A0${local.year}';
    expect(find.text(expected), findsOneWidget,
        reason: 'local date of 20:30 UTC (15\u00A0Oct on a Malaysian phone)');
  });

  testWidgets('16:10 photo with the stable cache key; each card is read once', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpWounds(tester);
    wounds.emit([_check('b.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14, 2), ppc: 10)]);
    await settle(tester);
    final frame = tester.widget<WoundImageFrame>(find.byType(WoundImageFrame));
    expect(frame.cacheKey, 'u1/b.jpg');
    expect(frame.aspectRatio, 16 / 10);
    expect(frame.onTap, isNull, reason: 'the card is the only tap target');
    final label = tester.getSemantics(find.byType(WoundSiteListCard)).label;
    expect('Left leg'.allMatches(label), hasLength(1), reason: label);
    expect(label, contains('Latest check: 14\u00A0Oct\u00A02026'));
    expect(label, contains('approximately 1.0 cm²'));
    handle.dispose();
  });

  testWidgets('refresh with a list showing: no loading view', (tester) async {
    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14), ppc: 10)]);
    await settle(tester);

    bloc.add(const PastRecordsStarted());
    await tester.pump();
    expect(find.text('Loading your wounds…'), findsNothing);
    expect(find.byType(WoundSiteListCard), findsOneWidget);
    await settle(tester);
  });

  testWidgets('refresh failure with a list showing: list kept + SnackBar', (tester) async {
    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14), ppc: 10)]);
    await settle(tester);

    wounds.fail(Exception('offline'));
    await settle(tester);
    expect(find.byType(WoundSiteListCard), findsOneWidget);
    expect(find.text("Couldn't load your wounds"), findsNothing);
    expect(find.text(kRefreshFailedMessage), findsOneWidget);
  });

  testWidgets('pull to refresh waits for the reload', (tester) async {
    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime.utc(2026, 10, 14), ppc: 10)]);
    await settle(tester);
    final before = wounds.getWoundsCalls;

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget, reason: 'still waiting');
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(wounds.getWoundsCalls, before + 1);
    expect(find.byType(RefreshProgressIndicator), findsNothing, reason: 'reload finished');
  });

  testWidgets('no overflow at 360pt, text scale 2.0, long names', (tester) async {
    await pumpWounds(tester, width: 360, height: 640, textScale: 2.0);
    wounds.emit([
      _check('a.jpg', site: 'Left leg below the knee, inner side', at: DateTime.utc(2026, 10, 14), ppc: 10, side: 40),
      _check('b.jpg', site: 'Head', at: DateTime.utc(2026, 9, 3), side: 300),
    ]);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a check with tissue data shows mask area without "approx."', (tester) async {
    await pumpWounds(tester);
    wounds.emit([
      WoundImageModel(
        userId: 'u1',
        imageUrl: '',
        originalImageName: 'm.jpg',
        boxes: [BoundingBoxModel(x: 0, y: 0, width: 50, height: 50)],
        createdAt: DateTime.utc(2026, 11, 14),
        woundType: 'Left leg',
        pixelsPerCm: 10,
        tissueComposition: const TissueComposition(
          granulationPercent: 70,
          sloughPercent: 20,
          necroticPercent: 10,
          bestK: 3,
          unclassifiedPixels: 0,
          totalPixels: 1200,
        ),
      ),
    ]);
    await settle(tester);
    expect(find.text('12.0 cm²'), findsOneWidget, reason: '1200 px ÷ 10² (mask), not box 25.0');
    expect(find.textContaining('approx'), findsNothing);
  });

  group('card area (decision AO, 7d)', () {
    WoundSiteSummary one(WoundImageModel c) => groupWoundSites([c]).single;

    test('box area: "approx." and "approximately" for screen readers', () {
      final site = one(_check('a.jpg', site: 'Leg', at: DateTime.utc(2026, 10, 14), ppc: 10));
      expect(WoundSiteListCard.areaTextOf(site), 'approx. 1.0 cm²');
      expect(WoundSiteListCard.spokenAreaOf(site), 'Area approximately 1.0 cm²');
    });

    test('uncalibrated: px²', () {
      final site = one(_check('a.jpg', site: 'Leg', at: DateTime.utc(2026, 10, 14)));
      expect(WoundSiteListCard.areaTextOf(site), 'approx. 100 px²');
    });

    test('mask area: no "approx."', () {
      final c = _check('a.jpg', site: 'Leg', at: DateTime.utc(2026, 10, 14), ppc: 10);
      final masked = WoundImageModel(
        userId: c.userId,
        imageUrl: c.imageUrl,
        originalImageName: c.originalImageName,
        boxes: c.boxes,
        createdAt: c.createdAt,
        woundType: c.woundType,
        pixelsPerCm: c.pixelsPerCm,
        tissueComposition: TissueComposition(
          granulationPercent: 100,
          sloughPercent: 0,
          necroticPercent: 0,
          bestK: 1,
          unclassifiedPixels: 0,
          totalPixels: 250,
        ),
      );
      expect(WoundSiteListCard.areaTextOf(one(masked)), '2.5 cm²');
    });

    test('nothing measured: "—" and "Area not available" (never "0 cm²")', () {
      final empty = WoundImageModel(
        userId: 'u1',
        imageUrl: '',
        originalImageName: 'e.jpg',
        boxes: const [],
        createdAt: DateTime.utc(2026, 10, 14),
        woundType: 'Leg',
        pixelsPerCm: 10,
      );
      final site = one(empty);
      expect(WoundSiteListCard.areaTextOf(site), '—');
      expect(WoundSiteListCard.spokenAreaOf(site), 'Area not available');
    });
  });

  testWidgets('card: no date line without a date; spoken label matches', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Leg', ppc: 10)]);
    await settle(tester);
    expect(find.textContaining('Latest check'), findsNothing);
    expect(tester.getSemantics(find.byType(WoundSiteListCard)).label, 'Leg, Area approximately 1.0 cm²');
    handle.dispose();
  });

  testWidgets('card: no overflow at 360pt, text scale 2.0, long site name', (tester) async {
    await pumpWounds(tester, width: 360, textScale: 2.0);
    wounds.emit([
      _check('a.jpg', site: 'Lower left leg, outer side above the ankle', at: DateTime.utc(2026, 10, 14), ppc: 10),
    ]);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photo retry reloads the list', (tester) async {
    await pumpWounds(tester);
    wounds.emit([_check('a.jpg', site: 'Leg', at: DateTime.utc(2026, 10, 14), ppc: 10)]);
    await settle(tester);
    final before = wounds.getWoundsCalls;
    tester.widget<WoundImageFrame>(find.byType(WoundImageFrame)).onRetry!();
    await settle(tester);
    expect(wounds.getWoundsCalls, greaterThan(before));
  });
}
