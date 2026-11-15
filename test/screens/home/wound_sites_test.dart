import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/shared/area_mapping.dart';
import 'package:verdasense/measurement/measurement.dart';
import 'package:verdasense/screens/wounds/blocs/past_records_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:wound_repository/wound_repository.dart';

/// A check with one 10×10 px box (100 px²); with [ppc] 10 that's 1 cm².
WoundImageModel _check(
  String name, {
  String? site,
  DateTime? at,
  double? ppc,
  double side = 10,
}) =>
    WoundImageModel(
      userId: 'u',
      imageUrl: 'https://x/$name',
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
      createdAt: at,
      woundType: site,
      pixelsPerCm: ppc,
    );

DateTime _d(int day) => DateTime(2026, 10, day);

void main() {
  test('groups by woundType; a missing woundType goes to Default Wound', () {
    final sites = groupWoundSites([
      _check('a', site: 'Left leg', at: _d(3)),
      _check('b', at: _d(2)),
      _check('c', site: 'Left leg', at: _d(1)),
    ]);
    expect(sites.map((s) => (s.site, s.checkCount)), [('Left leg', 2), (kDefaultWoundSite, 1)]);
  });

  test('checks are newest first; sites ordered by their latest check', () {
    final sites = groupWoundSites([
      _check('old-head', site: 'Head', at: _d(1)),
      _check('leg-1', site: 'Leg', at: _d(2)),
      _check('head-new', site: 'Head', at: _d(9)),
      _check('leg-2', site: 'Leg', at: _d(5)),
    ]);
    expect(sites.map((s) => s.site), ['Head', 'Leg']);
    expect(sites.first.checks.map((c) => c.originalImageName), ['head-new', 'old-head']);
    expect(sites.first.latestCheck.originalImageName, 'head-new');
  });

  test('undated checks sort after dated ones; equal dates fall back to site name', () {
    final sites = groupWoundSites([
      _check('undated', site: 'B'),
      _check('dated', site: 'B', at: _d(1)),
      _check('z', site: 'Z', at: _d(1)),
    ]);
    expect(sites.map((s) => s.site), ['B', 'Z']);
    expect(sites.first.checks.map((c) => c.originalImageName), ['dated', 'undated']);
  });

  test('latest area and delta use boxArea, in cm² when calibrated', () {
    final site = groupWoundSites([
      _check('new', site: 'Leg', at: _d(5), ppc: 10, side: 10), // 1 cm²
      _check('old', site: 'Leg', at: _d(1), ppc: 10, side: 20), // 4 cm²
    ]).single;
    expect(site.latestArea.calibrated, isTrue);
    expect(site.latestArea.value, closeTo(1, 1e-9));
    expect(site.areaDelta, closeTo(-3, 1e-9));
    expect(site.previousComparableCheck!.originalImageName, 'old');
    expect(site.areaSeries.map((a) => a.value).toList(), [closeTo(4, 1e-9), closeTo(1, 1e-9)]);
  });

  test('the delta skips checks measured differently (never cm² against px²)', () {
    final site = groupWoundSites([
      _check('new-cal', site: 'Leg', at: _d(9), ppc: 10, side: 10), // 1 cm²
      _check('mid-px', site: 'Leg', at: _d(5), side: 50), // 2500 px²
      _check('old-cal', site: 'Leg', at: _d(1), ppc: 10, side: 30), // 9 cm²
    ]).single;
    expect(site.previousComparableCheck!.originalImageName, 'old-cal');
    expect(site.areaDelta, closeTo(-8, 1e-9));
    expect(site.areaSeries, hasLength(2), reason: 'the px² check is left out of the series');
    expect(site.areaSeries.every((a) => a.calibrated), isTrue);
  });

  test('no comparable earlier check: delta and baseline are null', () {
    final single = groupWoundSites([_check('only', site: 'Leg', at: _d(1), ppc: 10)]).single;
    expect(single.areaDelta, isNull);
    expect(single.previousComparableCheck, isNull);
    expect(single.areaSeries, hasLength(1));

    final mixed = groupWoundSites([
      _check('new-px', site: 'Leg', at: _d(5)),
      _check('old-cal', site: 'Leg', at: _d(1), ppc: 10),
    ]).single;
    expect(mixed.latestArea.calibrated, isFalse);
    expect(mixed.areaDelta, isNull);
  });

  test('empty input gives no sites', () {
    expect(groupWoundSites(const []), isEmpty);
  });

  test('summaries are read-only', () {
    final site = groupWoundSites([_check('a', site: 'Leg', at: _d(1))]).single;
    expect(() => site.checks.add(_check('b')), throwsUnsupportedError);
  });

  test('PastRecordsState.checksFor returns a site’s checks, or all when null', () {
    final wounds = [
      _check('a', site: 'Leg', at: _d(3)),
      _check('b', site: 'Head', at: _d(2)),
      _check('c', site: 'Leg', at: _d(1)),
    ];
    final state = PastRecordsState(
      status: PastRecordsStatus.success,
      wounds: wounds,
      sites: groupWoundSites(wounds),
    );
    expect(state.checksFor('Leg').map((c) => c.originalImageName), ['a', 'c']);
    expect(state.checksFor(null), wounds);
    expect(state.checksFor('Elbow'), isEmpty);
  });

  group('display and cache helpers (R2, decision AI)', () {
    test('woundSiteLabel shows the default site as "Unnamed wound"', () {
      expect(woundSiteLabel(kDefaultWoundSite), kUnnamedWoundLabel);
      expect(woundSiteLabel('Left leg'), 'Left leg');
      expect(woundSiteOf(_check('a.jpg')), kDefaultWoundSite, reason: 'stored value unchanged');
    });

    test('woundImageCacheKey: stable per check, distinct between checks', () {
      final a = _check('1700000000.jpg');
      expect(woundImageCacheKey(a), 'u/1700000000.jpg');
      expect(woundImageCacheKey(_check('1700000000.jpg')), woundImageCacheKey(a));
      expect(woundImageCacheKey(_check('1700000001.jpg')), isNot(woundImageCacheKey(a)));
    });
  });

  group('mask area and same-method rules (T-c, decision AL)', () {
    WoundImageModel withMask(String name, {required String site, required DateTime at, int? pixels, double ppc = 10, double side = 50}) =>
        WoundImageModel(
          userId: 'u',
          imageUrl: 'https://x/$name',
          originalImageName: name,
          boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
          createdAt: at,
          woundType: site,
          pixelsPerCm: ppc,
          tissueComposition: pixels == null
              ? null
              : TissueComposition(
                  granulationPercent: 100,
                  sloughPercent: 0,
                  necroticPercent: 0,
                  bestK: 1,
                  unclassifiedPixels: 0,
                  totalPixels: pixels,
                ),
        );

    test('checkArea: mask with tissue data and a scale, else box', () {
      final m = checkArea(withMask('a', site: 'Leg', at: DateTime(2026, 10, 1), pixels: 1200));
      expect((m.value, m.source), (12.0, AreaSource.mask));
      final b = checkArea(withMask('b', site: 'Leg', at: DateTime(2026, 10, 1)));
      expect((b.value, b.source), (25.0, AreaSource.box));
    });

    test('change: mask − mask when both have it (not approx.)', () {
      final site = groupWoundSites([
        withMask('new', site: 'Leg', at: DateTime(2026, 10, 14), pixels: 1000),
        withMask('old', site: 'Leg', at: DateTime(2026, 10, 7), pixels: 1200),
      ]).single;
      expect(site.areaDelta, closeTo(-2, 1e-9));
      expect(site.deltaApproximate, isFalse);
    });

    test('change hidden when the last check used a different method (decision AM)', () {
      final site = groupWoundSites([
        withMask('new', site: 'Leg', at: DateTime(2026, 10, 14), pixels: 1000, side: 40),
        withMask('old', site: 'Leg', at: DateTime(2026, 10, 7), side: 50),
      ]).single;
      expect(site.latestArea.source, AreaSource.mask, reason: 'shown value is the mask area');
      expect(site.areaDelta, isNull, reason: 'never mask − box, and no box − box fallback');
    });

    test('change box − box when both checks are box-based (approx.)', () {
      final site = groupWoundSites([
        withMask('new', site: 'Leg', at: DateTime(2026, 10, 14), side: 40),
        withMask('old', site: 'Leg', at: DateTime(2026, 10, 7), side: 50),
      ]).single;
      expect(site.areaDelta, closeTo(16 - 25, 1e-9));
      expect(site.deltaApproximate, isTrue);
    });

    test('trend on the summary uses the rule', () {
      final site = groupWoundSites([
        withMask('new', site: 'Leg', at: DateTime(2026, 10, 22), pixels: 800),
        withMask('old', site: 'Leg', at: DateTime(2026, 10, 1), pixels: 1200),
      ]).single;
      expect(site.trend, MeasuredAreaTrend.decreasing);
      expect(groupWoundSites([withMask('one', site: 'Arm', at: DateTime(2026, 10, 1))]).single.trend,
          MeasuredAreaTrend.notEnoughData);
    });

    test('chart runs break where the method changes', () {
      const box = WoundArea(value: 1, calibrated: true);
      const mask = WoundArea(value: 1, calibrated: true, source: AreaSource.mask);
      expect(sameSourceRuns(const [box, box, mask, mask, box]), [
        [0, 1],
        [2, 3],
        [4],
      ]);
      expect(sameSourceRuns(const []), isEmpty);
    });
  });

  group('checkRowsOf / changeBetween (Progress rows, decision AN)', () {
    WoundImageModel c(String name, int day, {int? pixels, double side = 50, double? ppc = 10}) =>
        WoundImageModel(
          userId: 'u',
          imageUrl: '',
          originalImageName: name,
          boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
          createdAt: DateTime(2026, 10, day),
          woundType: 'Leg',
          pixelsPerCm: ppc,
          tissueComposition: pixels == null
              ? null
              : TissueComposition(
                  granulationPercent: 100,
                  sloughPercent: 0,
                  necroticPercent: 0,
                  bestK: 1,
                  unclassifiedPixels: 0,
                  totalPixels: pixels,
                ),
        );

    test('newest first; oldest is Baseline; first after a method change has neither', () {
      final rows = checkRowsOf([
        c('box1', 1, side: 60),
        c('box2', 8, side: 50),
        c('mask1', 15, pixels: 1200),
        c('mask2', 22, pixels: 1000),
      ]);
      expect(rows.map((r) => r.check.originalImageName), ['mask2', 'mask1', 'box2', 'box1']);
      // mask2 − mask1
      expect(rows[0].delta, closeTo(-2, 1e-9));
      expect(rows[0].deltaApproximate, isFalse);
      // first mask check after box checks
      expect(rows[1].delta, isNull);
      expect(rows[1].isBaseline, isFalse);
      // box2 − box1, approx.
      expect(rows[2].delta, closeTo(25 - 36, 1e-9));
      expect(rows[2].deltaApproximate, isTrue);
      // oldest
      expect(rows[3].isBaseline, isTrue);
      expect(rows[3].delta, isNull);
    });

    test('changeBetween: same unit and method only', () {
      expect(changeBetween(c('a', 2, pixels: 1000), c('b', 1, pixels: 1200))!.delta, closeTo(-2, 1e-9));
      expect(changeBetween(c('a', 2, pixels: 1000), c('b', 1)), isNull, reason: 'mask vs box');
      expect(changeBetween(c('a', 2, ppc: null), c('b', 1)), isNull, reason: 'px² vs cm²');
    });

    test('Home summary uses the same rule', () {
      final site = groupWoundSites([c('mask', 15, pixels: 1200), c('box', 8)]).single;
      expect(site.areaDelta, isNull);
      final same = groupWoundSites([c('m2', 15, pixels: 1000), c('m1', 8, pixels: 1200)]).single;
      expect(same.areaDelta, changeBetween(same.checks.first, same.checks.last)!.delta);
    });
  });

  group('undated checks (decision AN)', () {
    WoundImageModel c(String name, DateTime? at, {double side = 50}) => WoundImageModel(
          userId: 'u',
          imageUrl: '',
          originalImageName: name,
          boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
          createdAt: at,
          woundType: 'Leg',
          pixelsPerCm: 10,
        );

    test('history: undated last; never Baseline; no change either way', () {
      final rows = checkRowsOf([
        c('undated', null, side: 70),
        c('old', DateTime(2026, 10, 1), side: 60),
        c('new', DateTime(2026, 10, 8), side: 50),
      ]);
      expect(rows.map((r) => r.check.originalImageName), ['new', 'old', 'undated']);
      expect(rows[0].delta, closeTo(25 - 36, 1e-9), reason: 'new − old, skipping the undated one');
      expect(rows[1].isBaseline, isTrue, reason: 'oldest dated check');
      expect(rows[2].isBaseline, isFalse);
      expect(rows[2].delta, isNull);
    });

    test('changeBetween skips undated checks as current or previous', () {
      expect(changeBetween(c('a', null), c('b', DateTime(2026, 10, 1))), isNull);
      expect(changeBetween(c('a', DateTime(2026, 10, 8)), c('b', null)), isNull);
    });

    test('Home: the change never uses an undated check', () {
      final site = groupWoundSites([c('new', DateTime(2026, 10, 8)), c('undated', null, side: 70)]).single;
      expect(site.areaDelta, isNull);
      expect(site.previousComparableCheck, isNull);
    });

    test('chart points leave undated checks off', () {
      final site = groupWoundSites([
        c('new', DateTime(2026, 10, 8)),
        c('old', DateTime(2026, 10, 1)),
        c('undated', null),
      ]).single;
      expect(chartPointsFor(site).map((p) => p.date), [DateTime(2026, 10, 1), DateTime(2026, 10, 8)]);
    });
  });

  test('Leg case end to end: the summary trend is "not enough" (latest run only, AN)', () {
    WoundImageModel leg(DateTime at, double ppc, double w, double h, int? pixels) => WoundImageModel(
          userId: 'u',
          imageUrl: '',
          originalImageName: at.toIso8601String(),
          boxes: [BoundingBoxModel(x: 0, y: 0, width: w, height: h)],
          createdAt: at,
          woundType: 'Leg',
          pixelsPerCm: ppc,
          tissueComposition: pixels == null
              ? null
              : TissueComposition(
                  granulationPercent: 100,
                  sloughPercent: 0,
                  necroticPercent: 0,
                  bestK: 1,
                  unclassifiedPixels: 0,
                  totalPixels: pixels,
                ),
        );
    final site = groupWoundSites([
      leg(DateTime.utc(2026, 5, 7, 2, 26), 33.5571269162689, 308.955, 479.552, null),
      leg(DateTime.utc(2026, 6, 17, 18, 4), 31.0695334872614, 306.269, 537.313, null),
      leg(DateTime.utc(2026, 11, 15, 10, 28, 33), 19.2664993676515, 418.433, 430.858, 91856),
      leg(DateTime.utc(2026, 11, 15, 10, 30, 22), 44.9962406538412, 348.582, 499.701, 75636),
    ]).single;
    expect(site.trend, MeasuredAreaTrend.notEnoughData);
    // The chip stays mask − mask (option A): 37.4 − 247.5.
    expect(site.areaDelta, closeTo(37.36 - 247.46, 0.1));
  });
}
