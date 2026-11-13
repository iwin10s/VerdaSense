import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/measurement/measurement.dart';

import 'legacy_formulas.dart';

void main() {
  group('boxArea', () {
    test('single box, calibrated: px² ÷ ppc²', () {
      expect(boxArea(const [Size(100, 50)], 10), const WoundArea(value: 50, calibrated: true));
    });

    test('several boxes are summed', () {
      expect(boxArea(const [Size(100, 50), Size(20, 10)], 10), const WoundArea(value: 52, calibrated: true));
    });

    // CURRENT BEHAVIOUR, pinned: overlapping boxes are counted twice
    // (backlog "Overlapping boxes in box area").
    test('identical / overlapping boxes are counted twice (pinned)', () {
      expect(boxArea(const [Size(100, 100), Size(100, 100)], null).value, 20000);
    });

    test('no boxes → 0', () {
      expect(boxArea(const [], 10), const WoundArea(value: 0, calibrated: true));
      expect(boxArea(const [], null), const WoundArea(value: 0, calibrated: false));
    });

    test('no usable scale → uncalibrated px²', () {
      for (final ppc in [null, 0.0, -5.0]) {
        expect(boxArea(const [Size(30, 40)], ppc), const WoundArea(value: 1200, calibrated: false),
            reason: 'ppc = $ppc');
      }
    });
  });

  test('equivalence with _calculateArea before T-a', () {
    const boxSets = [
      <Size>[],
      [Size(100, 50)],
      [Size(123.4, 56.7), Size(8.9, 10.1)],
      [Size(3024, 4032)],
    ];
    for (final boxes in boxSets) {
      for (final ppc in [null, 0.0, -1.0, 1.0, 37.8, 112.5]) {
        expect(boxArea(boxes, ppc).value, legacyCalculateArea(boxes, ppc), reason: '$boxes ppc=$ppc');
      }
    }
  });
}
