import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/appointment/widgets/calendar_month_grid.dart';
import 'package:verdasense/theme/app_theme.dart';

Finder _day(int y, int m, int d) => find.byKey(ValueKey('calendar-day-$y-$m-$d'));

void main() {
  late List<DateTime> picked;

  Future<void> pump(WidgetTester tester, {DateTime? selected, double width = 375, double textScale = 1}) async {
    picked = [];
    tester.view.physicalSize = Size(width, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 900), textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CalendarMonthGrid(
              firstDay: DateTime(2026, 11, 17),
              lastDay: DateTime(2027, 2, 15),
              selectedDay: selected,
              onDaySelected: picked.add,
            ),
          ),
        ),
      ),
    ));
  }

  testWidgets('shows the first month; days before today are unavailable', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Monday, 16.*Nov.*2026, unavailable$')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Tuesday, 17.*Nov.*2026, today$')), findsOneWidget);
    await tester.tap(_day(2026, 11, 16));
    expect(picked, isEmpty, reason: 'disabled days do nothing');
    expect(tester.getSemantics(_day(2026, 11, 16)).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    await tester.tap(_day(2026, 11, 20));
    expect(picked, [DateTime(2026, 11, 20)]);
    handle.dispose();
  });

  testWidgets('cells are at least 48pt tall and the whole cell is tappable', (tester) async {
    await pump(tester, width: 320);
    final size = tester.getSize(_day(2026, 11, 20));
    expect(size.height, greaterThanOrEqualTo(48));
    // Tap near the cell's corner, outside the circle.
    final rect = tester.getRect(_day(2026, 11, 20));
    await tester.tapAt(rect.topLeft + const Offset(2, 2));
    expect(picked, [DateTime(2026, 11, 20)]);
  });

  testWidgets('selected day is announced as selected', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, selected: DateTime(2026, 11, 20));
    expect(
      tester.getSemantics(_day(2026, 11, 20)),
      matchesSemantics(label: 'Friday, 20 Nov 2026', isSelected: true, isButton: true, isEnabled: true,
          hasEnabledState: true, hasSelectedState: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('arrows stop at the window ends (Nov 2026 to Feb 2027)', (tester) async {
    await pump(tester);
    IconButton arrow(String tooltip) =>
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, tooltip == 'prev' ? Icons.chevron_left : Icons.chevron_right));
    expect(arrow('prev').onPressed, isNull);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
    }
    expect(find.text('February 2027'), findsOneWidget);
    expect(arrow('next').onPressed, isNull);
    expect(tester.widget<InkWell>(_day(2027, 2, 16)).onTap, isNull, reason: 'after the 90-day window');
    expect(tester.widget<InkWell>(_day(2027, 2, 15)).onTap, isNotNull);
  });

  testWidgets('no overflow on a 320pt screen at text scale 2.0 (numbers capped at 1.5×)', (tester) async {
    await pump(tester, width: 320, textScale: 2);
    expect(tester.takeException(), isNull);
    final scaler = MediaQuery.textScalerOf(tester.element(find.text('20')));
    expect(scaler.scale(10), 15);
  });
}
