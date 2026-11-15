import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('sizes 44 / 48 / 56', (tester) async {
    for (final (size, d) in [(ThumbSize.sm, 44.0), (ThumbSize.md, 48.0), (ThumbSize.lg, 56.0)]) {
      await pumpComponent(tester, WoundThumbnail(imageUrl: null, semanticLabel: 'x', size: size));
      expect(tester.getSize(find.byType(WoundThumbnail)), Size(d, d));
    }
  });

  testWidgets('no image (null or empty): image icon, no network request', (tester) async {
    for (final url in [null, '']) {
      await pumpComponent(tester, WoundThumbnail(imageUrl: url, semanticLabel: 'No photo'));
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsNothing);
    }
  });

  testWidgets('a URL loads through CachedNetworkImage with the given cacheKey', (tester) async {
    await pumpComponent(
      tester,
      const WoundThumbnail(
        imageUrl: 'https://example.com/signed?token=abc',
        semanticLabel: 'Wound photo, 14\u00A0Oct\u00A02026',
        cacheKey: 'u1/original_wound/1700000000.jpg',
      ),
    );
    final image = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    expect(image.imageUrl, 'https://example.com/signed?token=abc');
    expect(image.cacheKey, 'u1/original_wound/1700000000.jpg');
    expect(image.fit, BoxFit.cover);
  });

  testWidgets('without a cacheKey the URL is the key (default behaviour)', (tester) async {
    await pumpComponent(
      tester,
      const WoundThumbnail(imageUrl: 'https://example.com/a.jpg', semanticLabel: 'x'),
    );
    expect(tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).cacheKey, isNull);
  });

  testWidgets('screen readers hear the label as an image', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(
      tester,
      const WoundThumbnail(imageUrl: null, semanticLabel: 'Wound photo, 14\u00A0Oct\u00A02026'),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Wound photo, 14\u00A0Oct\u00A02026')),
      matchesSemantics(label: 'Wound photo, 14\u00A0Oct\u00A02026', isImage: true),
    );
    handle.dispose();
  });
}
