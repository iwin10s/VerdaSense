import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_theme.dart';

const _items = [
  AppNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home'),
  AppNavItem(icon: Icons.healing_outlined, activeIcon: Icons.healing, label: 'Wounds'),
  AppNavItem(icon: Icons.event_outlined, activeIcon: Icons.event, label: 'Appointments'),
  AppNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile'),
];

Future<void> _pumpNav(
  WidgetTester tester, {
  int index = 0,
  ValueChanged<int>? onSelected,
  double width = 393,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 800) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      ),
      home: Scaffold(
        body: const SizedBox.expand(),
        bottomNavigationBar: AppBottomNav(
          items: _items,
          currentIndex: index,
          onSelected: onSelected ?? (_) {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tapping an item fires onSelected with its index, including the active one',
      (tester) async {
    final taps = <int>[];
    await _pumpNav(tester, index: 0, onSelected: taps.add);
    await tester.tap(find.text('Wounds'));
    await tester.tap(find.text('Profile'));
    await tester.tap(find.text('Home'));
    expect(taps, [1, 3, 0]);
  });

  testWidgets('active item shows the filled icon in primary; others the outline icon',
      (tester) async {
    await _pumpNav(tester, index: 2);
    expect(find.byIcon(Icons.event), findsOneWidget);
    expect(find.byIcon(Icons.event_outlined), findsNothing);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(tester.widget<Icon>(find.byIcon(Icons.event)).color, AppColors.primary);
    expect(tester.widget<Icon>(find.byIcon(Icons.home_outlined)).color, AppColors.textSecondary);
    final active = tester.widget<Text>(find.text('Appointments'));
    final inactive = tester.widget<Text>(find.text('Home'));
    expect(active.style!.fontWeight, FontWeight.w600);
    expect(inactive.style!.fontWeight, FontWeight.w500);
  });

  testWidgets('semantics: selected state and "label, tab i of n"', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpNav(tester, index: 1);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Wounds, tab 2 of 4')),
      matchesSemantics(
        label: 'Wounds, tab 2 of 4',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Home, tab 1 of 4')),
      matchesSemantics(
        label: 'Home, tab 1 of 4',
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('each item is at least 48×48 and the bar is 64 tall', (tester) async {
    await _pumpNav(tester, width: 360);
    expect(tester.getSize(find.byType(AppBottomNav)).height, greaterThanOrEqualTo(64));
    for (final label in ['Home', 'Wounds', 'Appointments', 'Profile']) {
      final size = tester.getSize(
        find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
      );
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
    }
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('"Appointments" does not overflow at 360px, text scale $scale', (tester) async {
      await _pumpNav(tester, width: 360, textScale: scale, index: 2);
      expect(tester.takeException(), isNull);
      final label = find.text('Appointments');
      final cell = find.ancestor(of: label, matching: find.byType(InkWell));
      expect(tester.getRect(cell).contains(tester.getRect(label).topLeft), isTrue);
      expect(tester.getRect(label).right, lessThanOrEqualTo(tester.getRect(cell).right + 0.01));
    });
  }

  test('asserts reject an out-of-range index and too few items', () {
    expect(
      () => AppBottomNav(items: _items, currentIndex: 4, onSelected: (_) {}),
      throwsAssertionError,
    );
    expect(
      () => AppBottomNav(items: _items.sublist(0, 1), currentIndex: 0, onSelected: (_) {}),
      throwsAssertionError,
    );
  });
}
