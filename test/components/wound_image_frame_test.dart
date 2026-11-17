import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('fixed aspect ratio; contain by default, cover when asked; cacheKey passed', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 300,
        child: WoundImageFrame(
          imageUrl: 'https://x/a.jpg?token=1',
          cacheKey: 'u1/overlay/a.jpg',
          semanticLabel: 'Outline',
        ),
      ),
    );
    expect(tester.getSize(find.byType(AspectRatio)), const Size(300, 225));
    final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    expect(img.fit, BoxFit.contain);
    expect(img.cacheKey, 'u1/overlay/a.jpg');

    await pumpComponent(
      tester,
      const SizedBox(
        width: 300,
        child: WoundImageFrame(imageUrl: 'https://x/a.jpg', semanticLabel: 'x', fit: BoxFit.cover, aspectRatio: 16 / 10),
      ),
    );
    expect(tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).fit, BoxFit.cover);
    expect(tester.getSize(find.byType(AspectRatio)).height, closeTo(187.5, 0.01));
  });

  testWidgets('no image: neutral message, not tappable', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      SizedBox(width: 300, child: WoundImageFrame(imageUrl: null, semanticLabel: 'x', onTap: () => taps++)),
    );
    expect(find.text(WoundImageFrame.noImageText), findsOneWidget);
    await tester.tap(find.byType(WoundImageFrame));
    expect(taps, 0);
  });

  testWidgets('loading: spinner, no image or message, not tappable', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      SizedBox(
        width: 300,
        child: WoundImageFrame(imageUrl: 'https://x/a', isLoading: true, semanticLabel: 'x', onTap: () => taps++),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(WoundImageFrame.noImageText), findsNothing);
    expect(find.byType(CachedNetworkImage), findsNothing);
    await tester.tap(find.byType(WoundImageFrame));
    expect(taps, 0);
  });

  testWidgets('error: "Try again" reloads and calls onRetry', (tester) async {
    var retries = 0;
    await pumpComponent(
      tester,
      SizedBox(
        width: 300,
        child: WoundImageFrame(
          image: const AssetImage('missing/asset.png'),
          semanticLabel: 'x',
          onRetry: () => retries++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(WoundImageFrame.errorText), findsOneWidget);
    await tester.tap(find.widgetWithText(AppButton, 'Try again').evaluate().isEmpty
        ? find.byWidgetPredicate((w) => w is AppButton && w.label == 'Try again')
        : find.widgetWithText(AppButton, 'Try again'));
    expect(retries, 1);
  });

  testWidgets('tap opens; corner label; semantics image + label', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpComponent(
      tester,
      SizedBox(
        width: 300,
        child: WoundImageFrame(
          imageUrl: 'https://x/a.jpg',
          semanticLabel: 'Outline, 14 Oct 2026',
          cornerLabel: 'A · 16 Sep',
          onTap: () => taps++,
        ),
      ),
    );
    expect(find.text('A · 16 Sep'), findsOneWidget);
    await tester.tap(find.byType(InkWell));
    expect(taps, 1);
    final node = tester.getSemantics(find.bySemanticsLabel('Outline, 14 Oct 2026'));
    expect(node.hint, 'Opens full screen');
    expect(node.flagsCollection.isImage, isTrue);
    expect(node.flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  test('hero tags: unique per file and view', () {
    final tags = {
      for (final f in ['a.jpg', 'b.jpg'])
        for (final v in WoundImageView.values) woundImageHeroTag(f, v),
    };
    expect(tags, hasLength(8));
    expect(woundImageHeroTag('a.jpg+b.jpg', WoundImageView.overlay), isNot(woundImageHeroTag('a.jpg', WoundImageView.overlay)));
  });

  testWidgets('two frames + a viewer on one screen: no duplicate-hero error', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) {
          void open(String file) => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => FullScreenImageViewer(
                  imageUrl: 'https://x/$file',
                  heroTag: woundImageHeroTag(file, WoundImageView.tissueMap),
                ),
              ));
          return Scaffold(
            body: ListView(children: [
              // A and B of a comparison: same view, different files.
              WoundImageFrame(
                imageUrl: 'https://x/a.jpg',
                semanticLabel: 'A',
                heroTag: woundImageHeroTag('a.jpg', WoundImageView.tissueMap),
                onTap: () => open('a.jpg'),
              ),
              WoundImageFrame(
                imageUrl: 'https://x/b.jpg',
                semanticLabel: 'B',
                heroTag: woundImageHeroTag('b.jpg', WoundImageView.tissueMap),
              ),
              // Same file, another view.
              WoundImageFrame(
                imageUrl: 'https://x/a-overlay.jpg',
                semanticLabel: 'A outline',
                heroTag: woundImageHeroTag('a.jpg', WoundImageView.outline),
              ),
            ]),
          );
        },
      ),
    ));
    await tester.tap(find.bySemanticsLabel('A'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(FullScreenImageViewer), findsOneWidget);
  });

  testWidgets('small frames: icon-only message (text in semantics), no overflow', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(
      tester,
      const SizedBox(width: 140, child: WoundImageFrame(imageUrl: null, aspectRatio: 1, semanticLabel: 'A, photo')),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(find.text(WoundImageFrame.noImageText), findsNothing);
    expect(find.bySemanticsLabel(RegExp(WoundImageFrame.noImageText)), findsOneWidget);
    handle.dispose();
  });
}
