import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  const childKey = Key('child');
  const content = SizedBox(key: childKey, width: 100, height: 40);

  testWidgets('not tappable: no ripple, no button semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const AppCard(child: content));
    expect(find.descendant(of: find.byType(AppCard), matching: find.byType(InkWell)), findsNothing);
    expect(tester.getSemantics(find.byType(AppCard)), isNot(isSemantics(isButton: true)));
    handle.dispose();
  });

  testWidgets('tappable: tap fires, button semantics with label', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpComponent(
      tester,
      AppCard(onTap: () => taps++, semanticLabel: 'Left leg', child: content),
    );
    await tester.tap(find.byType(AppCard));
    expect(taps, 1);
    expect(tester.getSemantics(find.byType(AppCard)), isSemantics(isButton: true, label: 'Left leg'));
    handle.dispose();
  });

  testWidgets('padding none / md / lg = 0 / 16 / 20', (tester) async {
    const expected = {AppCardPadding.none: 0.0, AppCardPadding.md: 16.0, AppCardPadding.lg: 20.0};
    for (final entry in expected.entries) {
      await pumpComponent(tester, AppCard(padding: entry.key, child: content));
      final card = tester.getTopLeft(find.byType(AppCard));
      final child = tester.getTopLeft(find.byKey(childKey));
      expect(child - card, Offset(entry.value, entry.value), reason: entry.key.name);
    }
  });

  testWidgets('selected shows a check icon and selected semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const AppCard(variant: AppCardVariant.selected, child: content));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(tester.getSemantics(find.byType(AppCard)), isSemantics(isSelected: true));

    final shape = tester.widget<Material>(
      find.descendant(of: find.byType(AppCard), matching: find.byType(Material)).first,
    ).shape! as RoundedRectangleBorder;
    expect(shape.side.color, AppColors.primary);
    handle.dispose();
  });

  testWidgets('selected indicator can be turned off', (tester) async {
    await pumpComponent(
      tester,
      const AppCard(variant: AppCardVariant.selected, showSelectedIndicator: false, child: content),
    );
    expect(find.byIcon(Icons.check_circle), findsNothing);
  });

  testWidgets('non-selected variants show no indicator', (tester) async {
    for (final v in [AppCardVariant.outlined, AppCardVariant.subtle]) {
      await pumpComponent(tester, AppCard(variant: v, child: content));
      expect(find.byIcon(Icons.check_circle), findsNothing, reason: v.name);
    }
  });
}
