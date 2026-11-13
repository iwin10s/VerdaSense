import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('sizes are 28 / 40 / 48 / 64 and do not grow with text scale', (tester) async {
    const expected = {
      IconTileSize.sm: 28.0,
      IconTileSize.md: 40.0,
      IconTileSize.lg: 48.0,
      IconTileSize.xl: 64.0,
    };
    for (final scale in [1.0, 2.0]) {
      for (final entry in expected.entries) {
        await pumpComponent(tester, IconTile(icon: Icons.healing, size: entry.key), textScale: scale);
        expect(tester.getSize(find.byType(IconTile)), Size.square(entry.value),
            reason: '${entry.key.name} @ $scale');
      }
    }
  });

  testWidgets('decorative by default; labelled when semanticLabel is set', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const IconTile(icon: Icons.healing));
    expect(find.bySemanticsLabel('Clinic note'), findsNothing);

    await pumpComponent(tester, const IconTile(icon: Icons.healing, semanticLabel: 'Clinic note'));
    expect(find.bySemanticsLabel('Clinic note'), findsOneWidget);
    handle.dispose();
  });
}
