import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  testWidgets('unselected: tappable, no check icon', (tester) async {
    var taps = 0;
    await pumpComponent(tester, SelectChip(label: '9:00 AM', onTap: () => taps++));
    await tester.tap(find.byType(SelectChip));
    expect(taps, 1);
    expect(find.byIcon(Icons.check), findsNothing);
  });

  testWidgets('selected: check icon (not colour alone) and primary fill', (tester) async {
    await pumpComponent(tester, const SelectChip(label: '10:00 AM', selected: true, onTap: _noop));
    expect(find.byIcon(Icons.check), findsOneWidget);
    final material = tester.widget<Material>(
      find.descendant(of: find.byType(SelectChip), matching: find.byType(Material)).first,
    );
    expect(material.color, AppColors.primary);
  });

  testWidgets('disabled (taken): strikethrough, block icon, not tappable, read as unavailable', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpComponent(tester, SelectChip(label: '11:00 AM', enabled: false, onTap: () => taps++));
    await tester.tap(find.byType(SelectChip), warnIfMissed: false);
    expect(taps, 0);
    expect(find.byIcon(Icons.block), findsOneWidget);
    final text = tester.widget<Text>(find.text('11:00 AM'));
    expect(text.style!.decoration, TextDecoration.lineThrough);
    expect(find.bySemanticsLabel('11:00 AM, unavailable'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('semantics: button with selected state', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const SelectChip(label: '10:00 AM', selected: true, onTap: _noop));
    final data = tester.getSemantics(find.byType(SelectChip)).getSemanticsData();
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isSelected, Tristate.isTrue);
    handle.dispose();
  });

  testWidgets('at least 48px tall', (tester) async {
    await pumpComponent(tester, const Center(child: SelectChip(label: '9:00 AM', onTap: _noop)));
    expect(tester.getSize(find.byType(SelectChip)).height, greaterThanOrEqualTo(48));
  });

  testWidgets('long label wraps without overflow at 360px, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      const SelectChip(label: 'Lower left leg, outer side above the ankle', icon: Icons.location_on_outlined, onTap: _noop),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
