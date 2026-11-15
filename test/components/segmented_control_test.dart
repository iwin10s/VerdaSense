import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

const _three = [
  SegmentOption(label: 'Latest'),
  SegmentOption(label: 'Progress'),
  SegmentOption(label: 'Compare'),
];

/// Reference's current Zoom/Draw toggle, built exactly as
/// reference_object.dart's `_buildModeButton` builds it (§7 size check).
class _LegacyReferenceToggle extends StatelessWidget {
  const _LegacyReferenceToggle();

  Widget _button(BuildContext context, IconData icon, String label, bool isActive) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: isActive ? Colors.white : Colors.white70),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    color: isActive ? Colors.white : Colors.white70, fontWeight: FontWeight.bold)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(30),
        ),
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _button(context, Icons.zoom_in, 'Zoom', false),
            _button(context, Icons.edit, 'Draw', true),
          ],
        ),
      );
}

void main() {
  testWidgets('tapping another option fires onChanged; the selected one does not',
      (tester) async {
    final changes = <int>[];
    await pumpComponent(
      tester,
      SegmentedControl(options: _three, selectedIndex: 0, onChanged: changes.add),
    );
    await tester.tap(find.text('Compare'));
    await tester.tap(find.text('Latest'));
    expect(changes, [2]);
  });

  testWidgets('semantics: "label, tab i of n", selected state; disabled says unavailable',
      (tester) async {
    final handle = tester.ensureSemantics();
    final changes = <int>[];
    await pumpComponent(
      tester,
      SegmentedControl(
        options: const [
          SegmentOption(label: 'Outline'),
          SegmentOption(label: 'Tissue map', enabled: false),
        ],
        selectedIndex: 0,
        onChanged: changes.add,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Outline, tab 1 of 2')),
      matchesSemantics(
        label: 'Outline, tab 1 of 2',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        isInMutuallyExclusiveGroup: true,
      ),
    );
    expect(find.bySemanticsLabel('Tissue map, tab 2 of 2, unavailable'), findsOneWidget);
    await tester.tap(find.text('Tissue map'));
    expect(changes, isEmpty, reason: 'disabled option ignores taps');
    expect(tester.widget<Text>(find.text('Tissue map')).style!.color, AppColors.textDisabled);
    handle.dispose();
  });

  testWidgets('tabs and pill: 48px tracks; labels 14px; no overflow', (tester) async {
    for (final style in [SegmentedStyle.tabs, SegmentedStyle.pill]) {
      await pumpComponent(
        tester,
        SegmentedControl(options: _three, selectedIndex: 1, onChanged: (_) {}, style: style),
      );
      expect(tester.getSize(find.byType(SegmentedControl)).height, greaterThanOrEqualTo(48),
          reason: '$style');
      expect(tester.widget<Text>(find.text('Progress')).style!.fontSize, 14);
      expect(tester.takeException(), isNull, reason: '$style');
    }
  });

  testWidgets('tabs fills the width; pill and overlay fit their content', (tester) async {
    await pumpComponent(
      tester,
      SizedBox(
        width: 360,
        child: Column(children: [
          SegmentedControl(options: _three, selectedIndex: 0, onChanged: (_) {}),
          SegmentedControl(
              options: const [SegmentOption(label: 'Size'), SegmentOption(label: 'Tissue')],
              selectedIndex: 0,
              onChanged: (_) {},
              style: SegmentedStyle.pill),
        ]),
      ),
    );
    final controls = find.byType(SegmentedControl);
    expect(tester.getSize(controls.at(0)).width, 360);
    expect(tester.getSize(controls.at(1)).width, lessThan(360));
  });

  testWidgets('overlay is the same size as Reference\'s current Zoom/Draw toggle (§7)',
      (tester) async {
    await pumpComponent(
      tester,
      Column(mainAxisSize: MainAxisSize.min, children: [
        const _LegacyReferenceToggle(),
        SegmentedControl(
          style: SegmentedStyle.overlay,
          options: const [
            SegmentOption(label: 'Zoom', icon: Icons.zoom_in),
            SegmentOption(label: 'Draw', icon: Icons.edit),
          ],
          selectedIndex: 1,
          onChanged: (_) {},
        ),
      ]),
    );
    final legacy = tester.getSize(find.byType(_LegacyReferenceToggle));
    final overlay = tester.getSize(find.byType(SegmentedControl));
    expect((overlay.height - legacy.height).abs(), lessThanOrEqualTo(1),
        reason: 'legacy $legacy vs overlay $overlay');
    expect((overlay.width - legacy.width).abs(), lessThanOrEqualTo(1),
        reason: 'legacy $legacy vs overlay $overlay');
  });

  testWidgets('long labels: one line with ellipsis; no overflow at 360px, text scale 2.0',
      (tester) async {
    await pumpComponent(
      tester,
      SegmentedControl(
        options: const [
          SegmentOption(label: 'Outline of the wound'),
          SegmentOption(label: 'Tissue map'),
          SegmentOption(label: 'Comparison overlay'),
        ],
        selectedIndex: 0,
        onChanged: (_) {},
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(find.text('Outline of the wound'));
    expect((text.maxLines, text.overflow), (1, TextOverflow.ellipsis));
  });

  test('asserts 2–3 options and an index in range', () {
    expect(() => SegmentedControl(options: const [SegmentOption(label: 'A')], selectedIndex: 0, onChanged: (_) {}),
        throwsAssertionError);
    expect(() => SegmentedControl(options: _three, selectedIndex: 3, onChanged: (_) {}),
        throwsAssertionError);
  });
}
