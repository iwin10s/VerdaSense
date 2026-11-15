import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

const _minus = '−';

String _visible(WidgetTester tester) =>
    tester.widget<Text>(find.descendant(of: find.byType(AreaDeltaChip), matching: find.byType(Text)))
        .textSpan!
        .toPlainText()
        .replaceAll('￼', '');

void main() {
  test('values and units use the formatters, with the true minus sign', () {
    expect(const AreaDeltaChip(delta: -2.1).valueText, '${_minus}2.1 cm²');
    expect(const AreaDeltaChip(delta: 1.3).valueText, '+1.3 cm²');
    expect(const AreaDeltaChip(delta: -240, unit: DeltaUnit.px2).valueText, '${_minus}240 px²');
    expect(const AreaDeltaChip(delta: -29.2, unit: DeltaUnit.percent).valueText, '${_minus}29.2%');
    expect(const AreaDeltaChip(delta: 4, unit: DeltaUnit.percent).valueText, '+4.0%');
  });

  test('a change that rounds to zero is "No change"; null is "—"', () {
    expect(const AreaDeltaChip(delta: 0).valueText, 'No change');
    expect(const AreaDeltaChip(delta: 0.04).valueText, 'No change');
    expect(const AreaDeltaChip(delta: -0.04).valueText, 'No change');
    expect(const AreaDeltaChip(delta: 0.4, unit: DeltaUnit.px2).valueText, 'No change');
    expect(const AreaDeltaChip(delta: 0.06).valueText, '+0.1 cm²');
    expect(const AreaDeltaChip(delta: null).valueText, '—');
    expect(const AreaDeltaChip(delta: double.nan).valueText, '—');
  });

  test('screen readers hear words, never a minus sign', () {
    expect(const AreaDeltaChip(delta: -2.1, suffix: 'since 7\u00A0Oct\u00A02026').semanticsLabel,
        'Area 2.1 cm² smaller since 7\u00A0Oct\u00A02026');
    expect(const AreaDeltaChip(delta: 1.3).semanticsLabel, 'Area 1.3 cm² larger');
    expect(const AreaDeltaChip(delta: -29.2, unit: DeltaUnit.percent, suffix: 'overall').semanticsLabel,
        'Area 29.2% smaller overall');
    expect(const AreaDeltaChip(delta: 0).semanticsLabel, 'No change in area');
    expect(const AreaDeltaChip(delta: null).semanticsLabel, 'Area change not available');
  });

  testWidgets('icon and tone per case', (tester) async {
    final cases = [
      (-2.1, Icons.arrow_downward, AppColors.success),
      (1.3, Icons.arrow_upward, AppColors.danger),
      (0.0, Icons.trending_flat, AppColors.textSecondary),
      (null, Icons.remove, AppColors.textSecondary),
    ];
    for (final (delta, icon, color) in cases) {
      await pumpComponent(tester, AreaDeltaChip(delta: delta));
      expect(tester.widget<Icon>(find.byIcon(icon)).color, color, reason: '$delta');
    }
  });

  testWidgets('one pattern: no extra "↓" glyph; suffix inside the chip', (tester) async {
    await pumpComponent(tester, const AreaDeltaChip(delta: -2.1, suffix: 'since 7\u00A0Oct\u00A02026'));
    expect(_visible(tester), '${_minus}2.1 cm² since 7\u00A0Oct\u00A02026');
    expect(_visible(tester), isNot(contains('↓')));
  });

  testWidgets('chip is tinted; inline has no fill', (tester) async {
    await pumpComponent(tester, const AreaDeltaChip(delta: -2.1));
    expect(
      find.descendant(of: find.byType(AreaDeltaChip), matching: find.byType(DecoratedBox)),
      findsOneWidget,
    );
    await pumpComponent(tester, const AreaDeltaChip(delta: -2.1, style: DeltaStyle.inline));
    expect(
      find.descendant(of: find.byType(AreaDeltaChip), matching: find.byType(DecoratedBox)),
      findsNothing,
    );
  });

  testWidgets('semantics node carries the worded label', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const AreaDeltaChip(delta: -2.1, suffix: 'since 7\u00A0Oct\u00A02026'));
    expect(find.bySemanticsLabel('Area 2.1 cm² smaller since 7\u00A0Oct\u00A02026'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('long suffix wraps without overflow at 360px, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      const AreaDeltaChip(
        delta: -2.1,
        suffix: 'since the check on 7\u00A0Oct\u00A02026, measured with the same scale',
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('approximate: "approx." in the value, "approximately" for screen readers',
      (tester) async {
    const chip = AreaDeltaChip(delta: -2.1, approximate: true, suffix: 'since 7\u00A0Oct\u00A02026');
    expect(chip.valueText, 'approx. \u22122.1 cm²');
    expect(chip.semanticsLabel, 'Area approximately 2.1 cm² smaller since 7\u00A0Oct\u00A02026');
    expect(const AreaDeltaChip(delta: -2.1).valueText, '\u22122.1 cm²');
    await pumpComponent(tester, chip);
    expect(tester.takeException(), isNull);
  });
}
