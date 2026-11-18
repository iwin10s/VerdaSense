import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/upload/scale_check.dart';

ScaleSample _s(double? ppc, int? px) => ScaleSample(pixelsPerCm: ppc, maskPixels: px);

void main() {
  const prev = ScaleSample(pixelsPerCm: 40, maskPixels: 20000);

  bool warn(ScaleSample current, [ScaleSample? previous = prev]) =>
      scaleLooksInconsistent(previous: previous, current: current);

  group('the table from the Upload plan (decision AU)', () {
    test('line drawn too short: −45% scale, +5% pixels → warn', () => expect(warn(_s(22, 21000)), isTrue));
    test('same distance, wound shrank: −2.5% scale, −25% pixels → no warn', () {
      expect(warn(_s(39, 15000)), isFalse);
    });
    test('phone held closer: +50% scale, +120% pixels → no warn (pixels moved with the scale)', () {
      expect(warn(_s(60, 44000)), isFalse);
    });
    test('moderate redraw: −25% scale, −5% pixels → no warn (under 40%)', () {
      expect(warn(_s(30, 19000)), isFalse);
    });
  });

  group('edges', () {
    test('exactly 40% scale change is not "more than 40%"', () {
      expect(warn(_s(56, 20000)), isFalse, reason: '+40%');
      expect(warn(_s(24, 20000)), isFalse, reason: '−40%');
    });
    test('just over 40% warns (both directions)', () {
      expect(warn(_s(56.1, 20000)), isTrue);
      expect(warn(_s(23.9, 20000)), isTrue);
    });
    test('exactly ±15% pixels still counts as "barely changed"', () {
      expect(warn(_s(20, 17000)), isTrue, reason: '−15%');
      expect(warn(_s(20, 23000)), isTrue, reason: '+15%');
    });
    test('just outside ±15% pixels: no warn', () {
      expect(warn(_s(20, 16999)), isFalse);
      expect(warn(_s(20, 23001)), isFalse);
    });
  });

  group('no warning without data', () {
    test('first check of the site', () => expect(warn(_s(10, 20000), null), isFalse));
    test('previous check has no scale or no mask count', () {
      expect(warn(_s(10, 20000), _s(null, 20000)), isFalse);
      expect(warn(_s(10, 20000), _s(40, null)), isFalse);
      expect(warn(_s(10, 20000), _s(0, 20000)), isFalse);
    });
    test('this check has no scale or no mask count', () {
      expect(warn(_s(null, 20000)), isFalse);
      expect(warn(_s(10, null)), isFalse);
      expect(warn(_s(10, 0)), isFalse);
    });
  });
}
