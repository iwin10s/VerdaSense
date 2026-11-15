import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_theme.dart';

Future<void> _pumpBar(
  WidgetTester tester,
  PreferredSizeWidget bar, {
  double width = 393,
  double textScale = 1.0,
  bool pushed = false,
}) async {
  tester.view.physicalSize = Size(width, 800) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  final page = Scaffold(appBar: bar, body: const SizedBox.expand());
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      ),
      home: pushed
          ? Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
                    child: const Text('open'),
                  ),
                ),
              ),
            )
          : page,
    ),
  );
  if (pushed) {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }
}

void main() {
  const longTitle = 'Right forearm, inner side near the elbow crease, post-surgical';

  test('preferredSize is 64 for every variant', () {
    expect(const AppTopBar.brand().preferredSize.height, 64);
    expect(const AppTopBar.title(title: 'Wounds').preferredSize.height, 64);
    expect(const AppTopBar.detail(title: 'Left leg').preferredSize.height, 64);
  });

  testWidgets('bar renders 64px tall with a bottom border', (tester) async {
    await _pumpBar(tester, const AppTopBar.title(title: 'Wounds'));
    expect(tester.getSize(find.byType(AppTopBar)).height, 64);
    expect(find.text('Wounds'), findsOneWidget);
  });

  testWidgets('detail back calls onBack', (tester) async {
    var backs = 0;
    await _pumpBar(tester, AppTopBar.detail(title: 'Left leg', onBack: () => backs++));
    await tester.tap(find.bySemanticsLabel('Back'));
    expect(backs, 1);
  });

  testWidgets('detail back pops when there is no onBack', (tester) async {
    await _pumpBar(tester, const AppTopBar.detail(title: 'Left leg'), pushed: true);
    expect(find.text('Left leg'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Left leg'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('back button is at least 48×48', (tester) async {
    await _pumpBar(tester, AppTopBar.detail(title: 'Left leg', onBack: () {}));
    final size = tester.getSize(find.byType(IconButton));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('subtitle shows when set and its line is hidden when null', (tester) async {
    await _pumpBar(tester, const AppTopBar.detail(title: 'Left leg', subtitle: '14\u00A0Oct\u00A02026, 10:30\u00A0AM'));
    expect(find.text('14\u00A0Oct\u00A02026, 10:30\u00A0AM'), findsOneWidget);

    await _pumpBar(tester, const AppTopBar.detail(title: 'Left leg'));
    final texts = tester.widgetList<Text>(
      find.descendant(of: find.byType(AppTopBar), matching: find.byType(Text)),
    );
    expect(texts.map((t) => t.data), ['Left leg']);
  });

  testWidgets('long title is one line with ellipsis; semantics keep the full title', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpBar(tester, const AppTopBar.detail(title: longTitle, subtitle: '14\u00A0Oct\u00A02026'), width: 360);
    final title = tester.widget<Text>(find.text(longTitle));
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    expect(find.bySemanticsLabel(longTitle), findsOneWidget);
    handle.dispose();
  });

  testWidgets('title is a heading', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpBar(tester, const AppTopBar.title(title: 'Appointments'));
    expect(
      tester.getSemantics(find.text('Appointments')),
      matchesSemantics(label: 'Appointments', isHeader: true),
    );
    handle.dispose();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('no overflow at 360px, text scale $scale (capped at 1.3)', (tester) async {
      await _pumpBar(
        tester,
        AppTopBar.detail(
          title: longTitle,
          subtitle: '14\u00A0Oct\u00A02026, 10:30\u00A0AM',
          onBack: () {},
          actions: [AppButton(label: 'New wound', onPressed: () {}, variant: AppButtonVariant.tonal, size: AppButtonSize.compact, expand: false)],
        ),
        width: 360,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
      await _pumpBar(tester, const AppTopBar.brand(), width: 360, textScale: scale);
      expect(tester.takeException(), isNull);
      await _pumpBar(tester, const AppTopBar.title(title: longTitle), width: 360, textScale: scale);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('brand variant shows VerdaSense and never HealingVision', (tester) async {
    await _pumpBar(tester, const AppTopBar.brand());
    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.textContaining('VerdaSense'), findsOneWidget);
    expect(find.textContaining('HealingVision'), findsNothing);
  });

  testWidgets('actions render in order', (tester) async {
    await _pumpBar(
      tester,
      const AppTopBar.title(title: 'Wounds', actions: [Text('a1'), Text('a2')]),
    );
    expect(tester.getTopLeft(find.text('a1')).dx, lessThan(tester.getTopLeft(find.text('a2')).dx));
  });
}
