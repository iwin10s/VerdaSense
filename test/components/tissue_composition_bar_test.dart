import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  test('segment widths: proportional; under 5% gets a 3pt sliver; 0% gets nothing', () {
    final w = TissueCompositionBar.segmentWidths([78, 20, 2], 300);
    expect(w[2], closeTo(6, 1e-9), reason: '2% of 300 = 6, above the 3pt sliver');
    final tiny = TissueCompositionBar.segmentWidths([99, 0.5, 0.5], 300);
    expect(tiny[1], TissueCompositionBar.minSliver);
    expect(tiny[2], TissueCompositionBar.minSliver);
    expect(tiny.fold<double>(0, (a, b) => a + b), closeTo(300, 1e-9));
    final none = TissueCompositionBar.segmentWidths([100, 0, 0], 300);
    expect(none, [300, 0, 0]);
  });

  testWidgets('full: legend labels and whole percentages that sum to 100', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 340,
        child: TissueCompositionBar(granulationPercent: 71.6, sloughPercent: 23.1, necroticPercent: 5.3),
      ),
    );
    for (final t in TissueType.values) {
      expect(find.text(t.label), findsOneWidget);
    }
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('23%'), findsOneWidget);
    expect(find.text('5%'), findsOneWidget);
  });

  testWidgets('one tissue only (bestK 1): shown as is, no low-confidence message', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 340,
        child: TissueCompositionBar(granulationPercent: 100, sloughPercent: 0, necroticPercent: 0),
      ),
    );
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('0%'), findsNWidgets(2));
    expect(find.textContaining('retak'), findsNothing);
  });

  testWidgets('segments and swatches have a darker outline; slough uses the new yellow', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 340,
        child: TissueCompositionBar(granulationPercent: 50, sloughPercent: 40, necroticPercent: 10),
      ),
    );
    expect(AppColors.tissueSlough, const Color(0xFFFACC15));
    final boxes = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.color == AppColors.tissueSlough)
        .toList();
    expect(boxes, isNotEmpty);
    expect(boxes.every((d) => (d.border as Border).top.color == AppColors.tissueSloughEdge), isTrue);
  });

  testWidgets('not available: neutral message, no bar or legend', (tester) async {
    await pumpComponent(
      tester,
      const TissueCompositionBar(
        granulationPercent: 0,
        sloughPercent: 0,
        necroticPercent: 0,
        state: TissueDataState.notAvailable,
      ),
    );
    expect(find.text(TissueCompositionBar.notAvailableText), findsOneWidget);
    expect(find.byType(TissueLegend), findsNothing);
  });

  testWidgets('compact: mini bar + all three named percentages, no "Healthy" headline', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(
      tester,
      const SizedBox(
        width: 340,
        child: TissueCompositionBar(
          variant: TissueBarVariant.compact,
          dateLabel: '14 Oct',
          granulationPercent: 78,
          sloughPercent: 18,
          necroticPercent: 4,
        ),
      ),
    );
    expect(find.textContaining('Granulation 78%', findRichText: true), findsOneWidget);
    expect(find.textContaining('Slough 18%', findRichText: true), findsOneWidget);
    expect(find.textContaining('Necrotic 4%', findRichText: true), findsOneWidget);
    expect(find.textContaining('Healthy'), findsNothing, reason: 'no healing-score headline');
    expect(find.bySemanticsLabel(
        '14 Oct, Healthy (granulation) 78%, Slough (yellow, soft) 18%, Dead tissue (necrotic) 4%'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('compact: percentages wrap at 360pt, text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 328,
        child: TissueCompositionBar(
          variant: TissueBarVariant.compact,
          dateLabel: '14 Oct',
          granulationPercent: 78,
          sloughPercent: 18,
          necroticPercent: 4,
        ),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    final first = tester.getRect(find.textContaining('Granulation 78%', findRichText: true));
    final last = tester.getRect(find.textContaining('Necrotic 4%', findRichText: true));
    expect(last.top, greaterThan(first.top), reason: 'wrapped onto another line');
  });

  testWidgets('no overflow at 360pt, text scale 2.0 (longest labels)', (tester) async {
    await pumpComponent(
      tester,
      const SingleChildScrollView(
        child: SizedBox(
        width: 328,
        child: Column(children: [
          TissueCompositionBar(granulationPercent: 71.6, sloughPercent: 23.1, necroticPercent: 5.3),
          TissueCompositionBar(
            variant: TissueBarVariant.compact,
            dateLabel: '14 Oct',
            granulationPercent: 78,
            sloughPercent: 18,
            necroticPercent: 4,
          ),
        ]),
      ),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
  });
}
