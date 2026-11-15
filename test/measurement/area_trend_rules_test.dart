import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/measurement/measurement.dart';

final DateTime _t0 = DateTime.utc(2026, 9, 1);

/// A calibrated check [day] days after _t0 with box area [box] cm² and
/// optional mask area [mask] cm².
AreaPoint _p(int day, double box, {double? mask, bool calibrated = true, bool dated = true}) =>
    AreaPoint(
      at: dated ? _t0.add(Duration(days: day)) : null,
      box: WoundArea(value: box, calibrated: calibrated),
      mask: mask == null ? null : WoundArea(value: mask, calibrated: true, source: AreaSource.mask),
    );

void main() {
  const down = MeasuredAreaTrend.decreasing;
  const up = MeasuredAreaTrend.increasing;
  const flat = MeasuredAreaTrend.noClearChange;
  const none = MeasuredAreaTrend.notEnoughData;

  test('provisional constants', () {
    expect(kAreaTrendLookbackMin, const Duration(days: 14));
    expect(kAreaTrendLookbackMax, const Duration(days: 28));
    expect(kAreaTrendTarget, const Duration(days: 21));
    expect(kAreaTrendMinSpan, const Duration(days: 14));
    expect(kAreaTrendDecreaseThreshold, 0.10);
    expect(kAreaTrendIncreaseThreshold, 0.10);
  });

  group('not enough data', () {
    test('fewer than 2 usable checks', () {
      expect(measuredAreaTrend([]), none);
      expect(measuredAreaTrend([_p(0, 10)]), none);
    });
    test('span under 14 days', () {
      expect(measuredAreaTrend([_p(0, 10), _p(13, 5)]), none);
    });
    test('px² and undated checks are ignored', () {
      expect(measuredAreaTrend([_p(0, 10, calibrated: false), _p(21, 5)]), none);
      expect(measuredAreaTrend([_p(0, 10, dated: false), _p(21, 5)]), none);
      expect(measuredAreaTrend([_p(0, 100, calibrated: false), _p(0, 10), _p(21, 9.5)]), flat,
          reason: 'the px² check is never compared');
    });
    test('a baseline of 0', () {
      expect(measuredAreaTrend([_p(0, 0), _p(21, 5)]), none);
    });
  });

  group('main comparison (14–28 days, nearest 21)', () {
    test('thresholds: exactly ±10% counts; just inside is no clear change', () {
      expect(measuredAreaTrend([_p(0, 10), _p(21, 9)]), down);
      expect(measuredAreaTrend([_p(0, 10), _p(21, 11)]), up);
      expect(measuredAreaTrend([_p(0, 10), _p(21, 9.01)]), flat);
      expect(measuredAreaTrend([_p(0, 10), _p(21, 10.99)]), flat);
    });
    test('picks the check nearest 21 days inside the window', () {
      // Latest on day 30. Day 9 is 21 days before (baseline, 10 → 9 = −10%);
      // day 2 (28 days) would be 20 → 9.
      expect(measuredAreaTrend([_p(2, 20), _p(9, 10), _p(30, 9)]), down);
      // Day 9 (10 → 10.5, +5%) not day 2 (9 → 10.5, +17%).
      expect(measuredAreaTrend([_p(2, 9), _p(9, 10), _p(30, 10.5)]), flat);
    });
    test('tie: the older check wins', () {
      // Latest day 40; day 22 (18 days) and day 16 (24 days) are both 3 days
      // from 21. The older one (day 16, area 20) is used: 20 → 17 = −15%.
      expect(measuredAreaTrend([_p(16, 20), _p(22, 17.5), _p(40, 17)]), down);
    });
    test('the last two checks alone are never the comparison', () {
      // Latest day 30 vs day 9 (21 days): 10 → 10 = flat, though day 29 → 30
      // is a big drop.
      expect(measuredAreaTrend([_p(9, 10), _p(29, 20), _p(30, 10)]), flat);
    });
  });

  group('fallback: last 3 checks', () {
    test('no check in the window, consistent direction: first → last of the three', () {
      // Days 0, 1, 30: nothing is 14–28 days before day 30, so the last
      // three are used.
      expect(measuredAreaTrend([_p(0, 10), _p(1, 9.5), _p(30, 8)]), down, reason: '10 → 8 = −20%');
      expect(measuredAreaTrend([_p(0, 10), _p(1, 10.5), _p(30, 12)]), up);
    });
    test('direction flips: no clear change', () {
      expect(measuredAreaTrend([_p(0, 10), _p(1, 12), _p(30, 8)]), flat);
    });
    test('fewer than 3 checks: not enough data', () {
      expect(measuredAreaTrend([_p(0, 10), _p(40, 5)]), none);
    });
    test('the last three must span 14 days', () {
      // Checks 0, 40, 41, 42: no check 14–28 days before day 42, and the last
      // three (40–42) span 2 days.
      expect(measuredAreaTrend([_p(0, 20), _p(40, 10), _p(41, 9), _p(42, 8)]), none);
    });
  });

  group('same method', () {
    test('all compared checks have mask area: mask values are used', () {
      // Box 10 → 10 (flat), mask 5 → 4 (−20%).
      expect(measuredAreaTrend([_p(0, 10, mask: 5), _p(21, 10, mask: 4)]), down);
    });
    test('latest run only: earlier box checks are ignored after a switch to mask (decision AN)', () {
      // Old rule read box 10 → 10 as flat; the run is just the mask check.
      expect(measuredAreaTrend([_p(0, 10), _p(21, 10, mask: 4)]), none);
      // Mask run long enough: its own values decide (5 → 4 = −20%).
      expect(measuredAreaTrend([_p(0, 30), _p(1, 10, mask: 5), _p(22, 10, mask: 4)]), down);
    });

    test('latest run only: a switch back to box starts a box run', () {
      expect(measuredAreaTrend([_p(0, 10, mask: 5), _p(21, 9), _p(42, 8)]), down,
          reason: 'box run 9 → 8 over 21 days = −11%');
    });

    test('Leg case: older box checks + 2 mask checks 2 minutes apart → not enough checks', () {
      // Stored values from the simulator review (box areas; mask = px / ppc²).
      final may = AreaPoint(at: DateTime.utc(2026, 5, 7, 2, 26), box: const WoundArea(value: 131.6, calibrated: true));
      final jun = AreaPoint(at: DateTime.utc(2026, 6, 17, 18, 4), box: const WoundArea(value: 170.5, calibrated: true));
      final nov1 = AreaPoint(
        at: DateTime.utc(2026, 11, 15, 10, 28, 33),
        box: const WoundArea(value: 485.7, calibrated: true),
        mask: WoundArea(value: 91856 / (19.2665 * 19.2665), calibrated: true, source: AreaSource.mask),
      );
      final nov2 = AreaPoint(
        at: DateTime.utc(2026, 11, 15, 10, 30, 22),
        box: const WoundArea(value: 86.0, calibrated: true),
        mask: WoundArea(value: 75636 / (44.9962 * 44.9962), calibrated: true, source: AreaSource.mask),
      );
      expect(measuredAreaTrend([may, jun, nov1, nov2]), none,
          reason: 'run = the 2 mask checks, under 14 days apart; never a box-based result');
    });
  });
}
