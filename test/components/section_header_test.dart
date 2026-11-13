import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  testWidgets('title is a heading', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const SectionHeader(title: 'Monitored wounds'));
    expect(tester.getSemantics(find.text('Monitored wounds')), isSemantics(isHeader: true));
    handle.dispose();
  });

  testWidgets('overline is upper-cased', (tester) async {
    await pumpComponent(
      tester,
      const SectionHeader(title: 'Personal details', style: SectionHeaderStyle.overline),
    );
    expect(find.text('PERSONAL DETAILS'), findsOneWidget);
  });

  testWidgets('trailing text is grey, not a link', (tester) async {
    await pumpComponent(tester, const SectionHeader(title: 'Wounds', trailingText: '2 active sites'));
    final text = tester.widget<Text>(find.text('2 active sites'));
    expect(text.style?.color, AppColors.textSecondary);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('action needs both label and callback; tap calls it', (tester) async {
    await pumpComponent(tester, const SectionHeader(title: 'History', actionLabel: 'View all'));
    expect(find.text('View all'), findsNothing);

    var taps = 0;
    await pumpComponent(
      tester,
      SectionHeader(title: 'History', actionLabel: 'View all', onAction: () => taps++),
    );
    await tester.tap(find.text('View all'));
    expect(taps, 1);
    expect(tester.getSize(find.byType(TextButton)).height, greaterThanOrEqualTo(48));
  });

  testWidgets('long title wraps to at most 2 lines and keeps the action on screen at 360px', (tester) async {
    const title = 'Recent progress history for the left lower leg wound since surgery in September';
    await pumpComponent(
      tester,
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: SectionHeader(title: title, actionLabel: 'View all', onAction: _noop),
      ),
      width: 360,
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.text(title)).maxLines, 2);
    final action = tester.getRect(find.text('View all'));
    expect(action.left, greaterThanOrEqualTo(0));
    expect(action.right, lessThanOrEqualTo(360));
  });
}

void _noop() {}
