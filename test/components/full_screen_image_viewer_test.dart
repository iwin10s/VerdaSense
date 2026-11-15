import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_theme.dart';

void main() {
  Future<void> pumpViewer(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const FullScreenImageViewer(
                imageUrl: 'https://x/a.jpg',
                cacheKey: 'u1/a.jpg',
                heroTag: 'h',
                title: 'Tissue map, 14 Oct 2026',
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('48pt Close button inside the safe area closes the page', (tester) async {
    await pumpViewer(tester);
    final close = find.byTooltip(FullScreenImageViewer.closeLabel);
    expect(close, findsOneWidget);
    final size = tester.getSize(find.ancestor(of: close, matching: find.byType(SizedBox)).first);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(find.byType(SafeArea), findsOneWidget);
    await tester.tap(close);
    // Let the closing page transition finish.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(FullScreenImageViewer), findsNothing);
  });

  testWidgets('pinch zoom 1–5×; title read as the image label; decode capped', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpViewer(tester);
    final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect((viewer.minScale, viewer.maxScale), (1.0, 5.0));
    expect(find.bySemanticsLabel('Tissue map, 14 Oct 2026'), findsWidgets);
    final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    expect(img.cacheKey, 'u1/a.jpg');
    expect(img.memCacheWidth, isNotNull);
    expect(FullScreenImageViewer.decodeWidth(393, 3), 2358, reason: 'screen × pixel ratio × 2');
    handle.dispose();
  });
}
