import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('value, detail and overline label', (tester) async {
    await pumpComponent(tester, const StatTile(label: 'Date', value: 'Thu, 23 Oct 2026', detail: '10:30 AM'));
    expect(find.text('DATE'), findsOneWidget);
    expect(find.text('Thu, 23 Oct 2026'), findsOneWidget);
    expect(find.text('10:30 AM'), findsOneWidget);
  });

  testWidgets('missing value shows "—" and reads "not available"', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const StatTile(label: 'Wound area', value: null));
    expect(find.text('—'), findsOneWidget);
    expect(find.bySemanticsLabel('Wound area, not available'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('no label / detail: lines hidden; icon tile shown', (tester) async {
    await pumpComponent(tester, const StatTile(value: 'Video call', icon: Icons.videocam_outlined));
    expect(find.byType(IconTile), findsOneWidget);
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('one screen-reader node: label, value, detail', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const StatTile(value: 'Wound Care Clinic', detail: 'Suite 204', icon: Icons.location_on));
    expect(find.bySemanticsLabel('Wound Care Clinic, Suite 204'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('long text wraps without overflow at 360px, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      const StatTile(
        icon: Icons.location_on_outlined,
        value: 'Wound Care Clinic, Hospital Sultanah Aminah Johor Bahru',
        detail: 'Outpatient Pavilion, Suite 204, Jalan Persiaran Abu Bakar Sultan',
        trailing: Icon(Icons.chevron_right),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}
