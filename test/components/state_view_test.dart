import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_typography.dart';

import 'test_harness.dart';

void main() {
  testWidgets('loading shows a spinner and no actions', (tester) async {
    await pumpComponent(
      tester,
      const StateView(kind: StateViewKind.loading, title: 'Loading…', actionLabel: 'X', onAction: _noop),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loading…'), findsOneWidget);
    expect(find.byType(AppButton), findsNothing);
  });

  testWidgets('empty → neutral tile with default icon; error → warning tile with default icon',
      (tester) async {
    await pumpComponent(tester, const StateView(kind: StateViewKind.empty, title: 'Nothing yet'));
    var tile = tester.widget<IconTile>(find.byType(IconTile));
    expect(tile.tone, IconTileTone.neutral);
    expect(tile.icon, Icons.inbox_outlined);

    await pumpComponent(tester, const StateView(kind: StateViewKind.error, title: 'Failed'));
    tile = tester.widget<IconTile>(find.byType(IconTile));
    expect(tile.tone, IconTileTone.warning);
    expect(tile.icon, Icons.error_outline);
  });

  testWidgets('both actions fire and the details slot renders', (tester) async {
    var primary = 0;
    var secondary = 0;
    await pumpComponent(
      tester,
      StateView(
        kind: StateViewKind.error,
        title: "We couldn't read this photo clearly",
        details: const Text('tip'),
        actionLabel: 'Retake photo',
        onAction: () => primary++,
        secondaryActionLabel: 'Back to home',
        onSecondaryAction: () => secondary++,
      ),
    );
    expect(find.text('tip'), findsOneWidget);
    await tester.tap(find.textContaining('Retake photo'));
    await tester.tap(find.textContaining('Back to home'));
    expect((primary, secondary), (1, 1));
  });

  testWidgets('fullPage title uses headlineMd; inline uses titleMd', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        height: 600,
        child: StateView(kind: StateViewKind.empty, layout: StateViewLayout.fullPage, title: 'Full'),
      ),
    );
    expect(tester.widget<Text>(find.text('Full')).style?.fontSize, AppTypography.headlineMd.fontSize);

    await pumpComponent(tester, const StateView(kind: StateViewKind.empty, title: 'Inline'));
    expect(tester.widget<Text>(find.text('Inline')).style?.fontSize, AppTypography.titleMd.fontSize);
  });

  testWidgets('fullPage fills a bounded height', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        height: 500,
        child: StateView(
          kind: StateViewKind.error,
          layout: StateViewLayout.fullPage,
          title: 'Error',
          actionLabel: 'Retry',
          onAction: _noop,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(StateView)).height, 500);
  });

  testWidgets('fullPage inside a scroll view (unbounded height) lays out without errors', (tester) async {
    await pumpComponent(
      tester,
      ListView(
        children: const [
          StateView(
            kind: StateViewKind.empty,
            layout: StateViewLayout.fullPage,
            title: 'No wounds yet',
            message: 'Take a photo to start.',
            actionLabel: 'New wound check',
            onAction: _noop,
            secondaryActionLabel: 'Later',
            onSecondaryAction: _noop,
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('No wounds yet'), findsOneWidget);
    expect(tester.getSize(find.byType(StateView)).height, lessThan(852)); // natural height

    await pumpComponent(
      tester,
      const SingleChildScrollView(
        child: StateView(kind: StateViewKind.loading, layout: StateViewLayout.fullPage, title: 'Loading…'),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('long message at 360px and text scale 2.0 does not overflow', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        height: 700,
        child: StateView(
          kind: StateViewKind.error,
          layout: StateViewLayout.fullPage,
          title: "We couldn't read this photo clearly",
          message: 'Try better lighting, hold the phone parallel to the skin and keep the reference '
              'object in view. Then take the photo again.',
          actionLabel: 'Retake photo',
          onAction: _noop,
          secondaryActionLabel: 'Back to home',
          onSecondaryAction: _noop,
        ),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
