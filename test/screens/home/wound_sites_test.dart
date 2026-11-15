import 'package:flutter_test/flutter_test.dart';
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
}
