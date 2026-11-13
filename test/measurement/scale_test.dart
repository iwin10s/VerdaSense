import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/measurement/measurement.dart';

import 'legacy_formulas.dart';

void main() {
  group('containFit', () {
    test('wide area, tall image: height-limited', () {
      expect(containFit(const Size(400, 300), const Size(300, 400)), const Size(225, 300));
    });

    test('tall area, wide image: width-limited', () {
      expect(containFit(const Size(300, 600), const Size(400, 300)), const Size(300, 225));
    });

    test('exact aspect fit fills the area', () {
      expect(containFit(const Size(300, 400), const Size(600, 800)), const Size(300, 400));
    });

    test('image smaller than the area is scaled up', () {
      expect(containFit(const Size(393, 693), const Size(30, 40)), const Size(393, 524));
    });

    test('real phone case: 393×693 area, 3024×4032 photo', () {
      final fitted = containFit(const Size(393, 693), const Size(3024, 4032));
      expect(fitted.width, 393);
      expect(fitted.height, closeTo(524, 1e-9));
    });
  });

  test('baseScaleFor = fitted width / image width', () {
    expect(baseScaleFor(const Size(393, 524), const Size(3024, 4032)), 393 / 3024);
  });

  group('toImagePixels', () {
    test('divides by baseScale', () {
      expect(toImagePixels(const Offset(10, 20), 0.5), const Offset(20, 40));
      expect(toImagePixels(const Offset(10, 20), 1), const Offset(10, 20));
      expect(toImagePixels(const Offset(10, 20), 2), const Offset(5, 10));
    });
  });

  group('pixelsPerCm', () {
    test('horizontal and vertical lines', () {
      expect(pixelsPerCm(const Offset(0, 0), const Offset(200, 0), 2), 100);
      expect(pixelsPerCm(const Offset(5, 5), const Offset(5, 105), 4), 25);
    });

    test('diagonal 3-4-5 line', () {
      expect(pixelsPerCm(const Offset(0, 0), const Offset(30, 40), 5), 10);
    });

    test('direction does not matter', () {
      expect(pixelsPerCm(const Offset(30, 40), const Offset(0, 0), 5), 10);
    });

    // Raw-function behaviour, pinned as documentation. The length dialog only
    // passes values > 0, so these are never reached from the UI today.
    test('zero-length line gives 0 (pinned)', () {
      expect(pixelsPerCm(const Offset(7, 7), const Offset(7, 7), 2), 0);
    });

    test('cm = 0 gives infinity (pinned)', () {
      expect(pixelsPerCm(const Offset(0, 0), const Offset(10, 0), 0), double.infinity);
    });
  });

  group('equivalence with the pre-extraction code', () {
    const areas = [Size(393, 693), Size(393, 727), Size(360, 600), Size(800, 400), Size(300, 300)];
    const images = [Size(3024, 4032), Size(4032, 3024), Size(1080, 1920), Size(500, 500), Size(30, 40)];

    test('containFit + baseScaleFor match legacyFit bit for bit', () {
      for (final a in areas) {
        for (final i in images) {
          final legacy = legacyFit(a.width, a.height, i.width, i.height);
          final fitted = containFit(a, i);
          expect(fitted.width, legacy.fittedWidth, reason: '$a $i');
          expect(fitted.height, legacy.fittedHeight, reason: '$a $i');
          expect(baseScaleFor(fitted, i), legacy.baseScale, reason: '$a $i');
        }
      }
    });

    test('toImagePixels and pixelsPerCm match', () {
      const points = [Offset(0, 0), Offset(12.5, 99.25), Offset(392.9, 0.1)];
      for (final scale in [0.0975, 0.5, 1.0, 3.3]) {
        for (final p in points) {
          expect(toImagePixels(p, scale), legacyToImagePixels(p, scale));
        }
      }
      for (final cm in [0.5, 1.0, 2.54, 8.56]) {
        expect(pixelsPerCm(points[0], points[1], cm), legacyPixelsPerCm(points[0], points[1], cm));
        expect(pixelsPerCm(points[1], points[2], cm), legacyPixelsPerCm(points[1], points[2], cm));
      }
    });
  });
}
