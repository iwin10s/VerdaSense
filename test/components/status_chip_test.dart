import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  testWidgets('each tone maps to its fill and foreground colours', (tester) async {
    final expected = {
      StatusTone.primary: (AppColors.surfaceSelected, AppColors.primaryPressed),
      StatusTone.neutral: (AppColors.surfaceSubtle, AppColors.textSecondary),
      StatusTone.success: (AppColors.successBg, AppColors.success),
      StatusTone.warning: (AppColors.warningBg, AppColors.warning),
      StatusTone.danger: (AppColors.dangerBg, AppColors.danger),
    };
    for (final entry in expected.entries) {
      await pumpComponent(tester, StatusChip(label: 'L', icon: Icons.star, tone: entry.key));
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(StatusChip), matching: find.byType(DecoratedBox)),
      );
      expect((box.decoration as BoxDecoration).color, entry.value.$1, reason: '${entry.key}');
      expect(tester.widget<Icon>(find.byIcon(Icons.star)).color, entry.value.$2);
      expect(tester.widget<Text>(find.text('L')).style!.color, entry.value.$2);
    }
  });

  testWidgets('outlined: 1px border in the tone; default has none', (tester) async {
    BoxDecoration decoration() => tester
        .widget<DecoratedBox>(find.descendant(of: find.byType(StatusChip), matching: find.byType(DecoratedBox)))
        .decoration as BoxDecoration;
    for (final tone in StatusTone.values) {
      await pumpComponent(tester, StatusChip(label: 'L', icon: Icons.star, tone: tone, outlined: true));
      final border = decoration().border as Border;
      expect(border.top.color, StatusChip.borderFor(tone), reason: '$tone');
      expect(border.top.width, 1);
      expect(decoration().color, StatusChip.colorsFor(tone).$1, reason: 'fill unchanged');
    }
    await pumpComponent(tester, const StatusChip(label: 'L', icon: Icons.star));
    expect(decoration().border, isNull);
  });

  testWidgets('both sizes use 14px text; icon 16 (sm) / 18 (md); min heights 28 / 32',
      (tester) async {
    for (final (size, icon, minHeight) in [(ChipSize.sm, 16.0, 28.0), (ChipSize.md, 18.0, 32.0)]) {
      await pumpComponent(tester, StatusChip(label: 'Booked', icon: Icons.star, size: size));
      expect(tester.widget<Text>(find.text('Booked')).style!.fontSize, 14);
      expect(tester.widget<Icon>(find.byIcon(Icons.star)).size, icon);
      expect(tester.getSize(find.byType(StatusChip)).height, greaterThanOrEqualTo(minHeight));
    }
  });

  testWidgets('long labels wrap to two lines; screen readers get the full label', (tester) async {
    final handle = tester.ensureSemantics();
    const long = 'Waiting for the clinic to confirm this appointment time and room before the visit';
    await pumpComponent(
      tester,
      const SizedBox(width: 200, child: StatusChip(label: long, icon: Icons.schedule)),
    );
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, 2);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(find.bySemanticsLabel(long), findsOneWidget);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('no overflow at 360px, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      const Wrap(children: [
        StatusChip(label: 'Booked', icon: Icons.event_available, tone: StatusTone.primary),
        StatusChip(label: 'AI suggestion', icon: Icons.auto_awesome),
      ]),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}
