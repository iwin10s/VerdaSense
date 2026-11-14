import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_theme.dart';

/// Opens a reset-password style sheet (the Sign in "Forgot password?" case).
Future<void> _openResetSheet(
  WidgetTester tester, {
  double width = 393,
  double height = 852,
  double textScale = 1.0,
  void Function()? onSend,
  void Function()? onCancel,
}) async {
  tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  final controller = TextEditingController();
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: app!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showAppSheet<void>(
                context: context,
                builder: (sheetContext) => AppSheet(
                  title: 'Reset password',
                  subtitle: "We'll email you a reset link.",
                  primaryAction: AppButton(label: 'Send reset link', onPressed: onSend ?? () {}),
                  secondaryAction: AppButton(
                    label: 'Cancel',
                    variant: AppButtonVariant.text,
                    onPressed: onCancel ?? () => Navigator.pop(sheetContext),
                  ),
                  child: AppTextField(
                    controller: controller,
                    label: 'Email',
                    hint: 'name@example.com',
                    helperText: 'Make sure you can open this inbox to get the reset link.',
                    keyboardType: TextInputType.emailAddress,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void _showKeyboard(WidgetTester tester, double logicalHeight) {
  tester.view.viewInsets = FakeViewPadding(bottom: logicalHeight * tester.view.devicePixelRatio);
}

void main() {
  testWidgets('shows handle, heading title, subtitle, child and stacked actions (primary on top)',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _openResetSheet(tester);
    expect(find.text('Reset password'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Reset password')),
      matchesSemantics(label: 'Reset password', isHeader: true),
    );
    expect(find.text("We'll email you a reset link."), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    final send = tester.getRect(find.text('Send reset link'));
    final cancel = tester.getRect(find.text('Cancel'));
    expect(send.top, lessThan(cancel.top));
    handle.dispose();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets(
        'small phone (320×568) with a 260px keyboard: the focused field stays above the keyboard, '
        'text scale $scale', (tester) async {
      await _openResetSheet(tester, width: 320, height: 568, textScale: scale);

      // Focus the field, then the keyboard opens (as on a device).
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      _showKeyboard(tester, 260);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // The field keeps focus (and so the keyboard) when the layout adapts.
      expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
      const visibleBottom = 568.0 - 260.0;
      final field = tester.getRect(find.byType(EditableText));
      expect(field.top, greaterThanOrEqualTo(0));
      expect(field.bottom, lessThanOrEqualTo(visibleBottom));

      // Everything else is reachable by scrolling, not cut off.
      await tester.scrollUntilVisible(
        find.text('Cancel'),
        50,
        scrollable: find.descendant(of: find.byType(AppSheet), matching: find.byType(Scrollable)).first,
      );
      expect(tester.getRect(find.text('Cancel')).bottom, lessThanOrEqualTo(visibleBottom));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without the keyboard the sheet fits a small phone at text scale 2.0',
      (tester) async {
    await _openResetSheet(tester, width: 320, height: 568, textScale: 2.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cancel and barrier tap dismiss the sheet', (tester) async {
    await _openResetSheet(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsNothing);
  });

  testWidgets('primary action fires', (tester) async {
    var sent = 0;
    await _openResetSheet(tester, onSend: () => sent++);
    await tester.tap(find.text('Send reset link'));
    expect(sent, 1);
  });

  testWidgets('long content scrolls instead of overflowing', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showAppSheet<void>(
                context: context,
                builder: (_) => AppSheet(
                  title: 'Select a wound image',
                  child: Column(
                    children: [for (var i = 0; i < 40; i++) SizedBox(height: 48, child: Text('Row $i'))],
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Row 39'),
      200,
      scrollable: find.descendant(of: find.byType(AppSheet), matching: find.byType(Scrollable)).first,
    );
    expect(find.text('Row 39'), findsOneWidget);
  });
}
