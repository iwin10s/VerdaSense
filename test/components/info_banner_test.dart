import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('each tone shows its own icon', (tester) async {
    const expected = {
      InfoBannerTone.info: Icons.info,
      InfoBannerTone.neutral: Icons.info_outline,
      InfoBannerTone.warning: Icons.warning_amber,
      InfoBannerTone.success: Icons.check_circle,
      InfoBannerTone.danger: Icons.error_outline,
    };
    for (final e in expected.entries) {
      await pumpComponent(tester, InfoBanner(tone: e.key, message: 'm'));
      expect(find.byIcon(e.value), findsOneWidget, reason: e.key.name);
    }
  });

  testWidgets('title is a bold lead-in in the same paragraph', (tester) async {
    await pumpComponent(
      tester,
      const InfoBanner(tone: InfoBannerTone.warning, title: 'Emergency?', message: 'Go to the nearest ED.'),
    );
    final rich = tester.widget<RichText>(
      find.descendant(of: find.byType(InfoBanner), matching: find.byType(RichText)).last,
    );
    expect(rich.text.toPlainText(), 'Emergency? Go to the nearest ED.');
    TextSpan? lead;
    rich.text.visitChildren((span) {
      if (span is TextSpan && span.text == 'Emergency? ') lead = span;
      return lead == null;
    });
    expect(lead?.style?.fontWeight, FontWeight.w600);
  });

  testWidgets('caption has no background box', (tester) async {
    await pumpComponent(
      tester,
      const InfoBanner(layout: InfoBannerLayout.caption, icon: Icons.lock_outline, message: 'Private.'),
    );
    expect(find.descendant(of: find.byType(InfoBanner), matching: find.byType(DecoratedBox)), findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
  });

  testWidgets('long text and a trailing button do not overflow at 360px, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      const Padding(
        padding: EdgeInsets.all(20),
        child: InfoBanner(
          message: 'Select two records to compare. This message is long enough to wrap several times.',
          trailing: AppButton(
            label: 'Capture now',
            size: AppButtonSize.compact,
            expand: false,
            onPressed: _noop,
          ),
        ),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
