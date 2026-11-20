// Pumps the whole component gallery on a 360px-wide phone at text scale 1.0
// and 2.0 and scrolls through every section. Any overflow or layout error
// fails the test, so every component added to the gallery is checked too.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/dev/component_gallery_screen.dart';
import 'package:verdasense/theme/app_theme.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('gallery has no overflow at 360px, text scale $scale', (tester) async {
      tester.view.physicalSize = const Size(360, 780) * tester.view.devicePixelRatio;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: app!,
          ),
          home: const ComponentGalleryScreen(),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final list = find.byType(ListView).first;
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      );
      var guard = 0;
      while (scrollable.position.pixels < scrollable.position.maxScrollExtent && guard++ < 400) {
        // Jump instead of dragging: a drag over a scrollable child (e.g. a
        // multi-line text field) would scroll that child, not the gallery.
        scrollable.position.jumpTo(
          (scrollable.position.pixels + 400).clamp(0.0, scrollable.position.maxScrollExtent),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'at offset ${scrollable.position.pixels}');
      }
      expect(scrollable.position.pixels, scrollable.position.maxScrollExtent, reason: 'reached the end');
    });
  }
}
