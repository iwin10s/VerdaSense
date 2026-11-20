import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/measurement/measurement.dart';

import 'legacy_formulas.dart';

void main() {
  Rect convert(Size ui, Size image, Rect box) =>
      uiBoxesToImage(uiSize: ui, imageSize: image, boxes: [box]).single;

  group('uiBoxesToImage', () {
    test('letterbox left/right: tall image in a wide area', () {
      // 400×400 area, 200×400 image → scale 1, displayed 200×400, dx = 100.
      final r = convert(const Size(400, 400), const Size(200, 400), const Rect.fromLTRB(110, 10, 210, 110));
      expect(r, const Rect.fromLTRB(10, 10, 110, 110));
    });

    test('letterbox top/bottom: wide image in a tall area', () {
      // 400×800 area, 800×400 image → scale 0.5, displayed 400×200, dy = 300.
      final r = convert(const Size(400, 800), const Size(800, 400), const Rect.fromLTRB(0, 300, 200, 400));
      expect(r, const Rect.fromLTRB(0, 0, 400, 200));
    });

    test('exact fit: no offset', () {
      final r = convert(const Size(300, 400), const Size(600, 800), const Rect.fromLTRB(30, 40, 60, 80));
      expect(r, const Rect.fromLTRB(60, 80, 120, 160));
    });

    test('image smaller than the area is upscaled', () {
      // 400×400 area, 100×200 image → scale 2, displayed 200×400, dx = 100.
      final r = convert(const Size(400, 400), const Size(100, 200), const Rect.fromLTRB(100, 0, 300, 400));
      expect(r, const Rect.fromLTRB(0, 0, 100, 200));
    });

    test('several boxes keep their order', () {
      final out = uiBoxesToImage(
        uiSize: const Size(300, 400),
        imageSize: const Size(300, 400),
        boxes: const [Rect.fromLTRB(0, 0, 10, 10), Rect.fromLTRB(20, 20, 40, 40)],
      );
      expect(out, const [Rect.fromLTRB(0, 0, 10, 10), Rect.fromLTRB(20, 20, 40, 40)]);
    });

    test('round trip UI → image → UI', () {
      const ui = Size(393, 727);
      const image = Size(3024, 4032);
      const box = Rect.fromLTRB(50.5, 120.25, 300, 400);
      final r = convert(ui, image, box);
      final scale = (ui.width / image.width).clamp(0.0, ui.height / image.height);
      final dx = (ui.width - image.width * scale) / 2;
      final dy = (ui.height - image.height * scale) / 2;
      final back = Rect.fromLTRB(r.left * scale + dx, r.top * scale + dy, r.right * scale + dx, r.bottom * scale + dy);
      expect(back.left, closeTo(box.left, 1e-9));
      expect(back.top, closeTo(box.top, 1e-9));
      expect(back.right, closeTo(box.right, 1e-9));
      expect(back.bottom, closeTo(box.bottom, 1e-9));
    });

    test('real phone case: 393×727 body, 3024×4032 portrait photo', () {
      // scale = 393/3024; displayed height 524, dy = (727 − 524) / 2 = 101.5.
      final r = convert(const Size(393, 727), const Size(3024, 4032), const Rect.fromLTRB(0, 101.5, 393, 625.5));
      expect(r.left, closeTo(0, 1e-9));
      expect(r.top, closeTo(0, 1e-9));
      expect(r.right, closeTo(3024, 1e-9));
      expect(r.bottom, closeTo(4032, 1e-9));
    });

    // CURRENT BEHAVIOUR, pinned (component_inventory.md §7a risk 1).
    // Batch T-b changes this test on purpose (clamping).
    test('box partly in the letterbox band is NOT clamped (pinned)', () {
      // 400×400 area, 200×400 image → dx = 100. Box starts at x = 50 (in the band).
      final r = convert(const Size(400, 400), const Size(200, 400), const Rect.fromLTRB(50, 0, 150, 100));
      expect(r, const Rect.fromLTRB(-50, 0, 50, 100));
    });

    test('box entirely in the letterbox band converts to off-image coordinates (pinned)', () {
      final r = convert(const Size(400, 400), const Size(200, 400), const Rect.fromLTRB(310, 0, 390, 50));
      expect(r, const Rect.fromLTRB(210, 0, 290, 50));
    });
  });

  test('equivalence with UploadBloc.convertUiBoxesToOriginal before T-a', () {
    const uis = [Size(393, 727), Size(360, 600), Size(800, 400), Size(400, 400)];
    const images = [Size(3024, 4032), Size(4032, 3024), Size(1080, 1920), Size(200, 400), Size(30, 40)];
    const boxes = [
      Rect.fromLTRB(0, 0, 10, 10),
      Rect.fromLTRB(12.3, 45.6, 200.1, 300.9),
      Rect.fromLTRB(-5, 700, 395, 730),
    ];
    for (final ui in uis) {
      for (final image in images) {
        final legacy = legacyConvertUiBoxesToOriginal(
          uiBoxes: boxes,
          uiWidth: ui.width,
          uiHeight: ui.height,
          imageWidth: image.width,
          imageHeight: image.height,
        );
        expect(uiBoxesToImage(uiSize: ui, imageSize: image, boxes: boxes), legacy, reason: '$ui $image');
      }
    }
  });

  group('clampBoxesToImage (T-b, decision AK)', () {
    const image = Size(300, 400);

    test('a box fully inside is unchanged', () {
      const box = Rect.fromLTRB(10, 20, 110, 220);
      expect(clampBoxesToImage([box], image), [box]);
    });

    test('a box partly outside is clamped to the edges', () {
      expect(
        clampBoxesToImage([const Rect.fromLTRB(-50, -10, 120, 450)], image),
        [const Rect.fromLTRB(0, 0, 120, 400)],
      );
      expect(
        clampBoxesToImage([const Rect.fromLTRB(250, 300, 360, 420)], image),
        [const Rect.fromLTRB(250, 300, 300, 400)],
      );
    });

    test('a box entirely outside is dropped', () {
      expect(clampBoxesToImage([const Rect.fromLTRB(-80, -60, -10, -5)], image), isEmpty);
      expect(clampBoxesToImage([const Rect.fromLTRB(10, 410, 100, 480)], image), isEmpty);
    });

    test('a box with under 1 px left inside the photo is dropped', () {
      // 0.6 px wide sliver along the right edge.
      expect(clampBoxesToImage([const Rect.fromLTRB(299.4, 50, 340, 90)], image), isEmpty);
      // Exactly 1 px is kept.
      expect(clampBoxesToImage([const Rect.fromLTRB(299, 50, 340, 90)], image),
          [const Rect.fromLTRB(299, 50, 300, 90)]);
      expect(kMinBoxSidePx, 1);
    });

    test('a mix keeps the valid boxes, in order', () {
      final result = clampBoxesToImage(const [
        Rect.fromLTRB(10, 10, 50, 50),
        Rect.fromLTRB(-90, -90, -10, -10),
        Rect.fromLTRB(280, 380, 330, 430),
      ], image);
      expect(result, const [Rect.fromLTRB(10, 10, 50, 50), Rect.fromLTRB(280, 380, 300, 400)]);
    });

    test('empty list and zero-size boxes', () {
      expect(clampBoxesToImage(const [], image), isEmpty);
      expect(clampBoxesToImage(const [Rect.fromLTRB(5, 5, 5, 5)], image), isEmpty);
    });
  });

  group('imageBoxToUi', () {
    test('letterbox left/right: image pixels to UI', () {
      // 400×400 area, 200×400 image → scale 1, dx = 100.
      final r = imageBoxToUi(
          uiSize: const Size(400, 400), imageSize: const Size(200, 400), box: const Rect.fromLTRB(10, 10, 110, 110));
      expect(r, const Rect.fromLTRB(110, 10, 210, 110));
    });

    test('round trip with uiBoxesToImage, both letterbox directions and a downscale', () {
      for (final (ui, image) in [
        (const Size(400, 400), const Size(200, 400)),
        (const Size(393, 700), const Size(3000, 4000)),
        (const Size(393, 500), const Size(4000, 3000)),
      ]) {
        const box = Rect.fromLTRB(120, 340, 1450, 2100);
        final back = convert(ui, image, imageBoxToUi(uiSize: ui, imageSize: image, box: box));
        expect(back.left, closeTo(box.left, 1e-6));
        expect(back.top, closeTo(box.top, 1e-6));
        expect(back.right, closeTo(box.right, 1e-6));
        expect(back.bottom, closeTo(box.bottom, 1e-6));
      }
    });
  });
}
