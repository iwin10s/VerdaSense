import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_theme.dart';

Future<void> _openDialog(
  WidgetTester tester,
  WidgetBuilder builder, {
  double width = 393,
  double height = 852,
  double textScale = 1.0,
  bool barrierDismissible = true,
}) async {
  tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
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
              onPressed: () => showAppDialog<void>(
                context: context,
                builder: builder,
                barrierDismissible: barrierDismissible,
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

const _termsLastLine = 'End of terms.';

/// The Create account Terms & Medical Disclaimer dialog, as the screen will
/// build it: the checkbox state lives in the screen's StatefulBuilder.
Widget _termsDialog(BuildContext context, {VoidCallback? onAccept}) {
  var accepted = false;
  return StatefulBuilder(
    builder: (context, setState) => AppDialog(
      title: 'Terms & Medical Disclaimer',
      message: 'Please read and accept the following terms to continue.',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 30; i++)
            Text('• Term $i: VerdaSense is a decision support tool, not a diagnostic tool.'),
          const Text(_termsLastLine),
          CheckboxListTile(
            value: accepted,
            onChanged: (v) => setState(() => accepted = v ?? false),
            title: const Text('I accept the Terms of Use and Medical Disclaimer'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
      primaryAction: AppButton(
        label: 'Accept & sign up',
        onPressed: accepted ? (onAccept ?? () => Navigator.pop(context)) : null,
      ),
      secondaryAction: AppButton(
        label: 'Cancel',
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.pop(context),
      ),
    ),
  );
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('Terms: long content scrolls, both actions stay visible at 360×640, text scale $scale',
        (tester) async {
      await _openDialog(tester, _termsDialog, width: 360, height: 640, textScale: scale, barrierDismissible: false);
      expect(tester.takeException(), isNull);

      // Actions are on screen and hit-testable without scrolling.
      for (final label in ['Accept & sign up', 'Cancel']) {
        final r = tester.getRect(find.text(label));
        expect(r.bottom, lessThanOrEqualTo(640), reason: label);
        expect(r.top, greaterThanOrEqualTo(0), reason: label);
      }
      expect(find.byType(Scrollbar), findsOneWidget);

      // The body scrolls to its last line.
      await tester.scrollUntilVisible(
        find.text(_termsLastLine),
        100,
        scrollable: find.descendant(of: find.byType(AppDialog), matching: find.byType(Scrollable)).first,
      );
      expect(tester.getRect(find.text(_termsLastLine)).bottom,
          lessThan(tester.getRect(find.text('Accept & sign up')).top));
    });
  }

  testWidgets('Terms: primary is disabled until the box is ticked; barrier does not dismiss',
      (tester) async {
    var accepted = 0;
    await _openDialog(
      tester,
      (c) => _termsDialog(c, onAccept: () => accepted++),
      barrierDismissible: false,
    );
    await tester.tap(find.text('Accept & sign up'));
    expect(accepted, 0);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byType(Checkbox),
      100,
      scrollable: find.descendant(of: find.byType(AppDialog), matching: find.byType(Scrollable)).first,
    );
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Accept & sign up'));
    expect(accepted, 1);
  });

  testWidgets('Cancel appointment: destructive tone, approved copy, both callbacks fire',
      (tester) async {
    var cancelled = 0;
    var kept = 0;
    await _openDialog(
      tester,
      (c) => AppDialog(
        tone: AppDialogTone.destructive,
        title: 'Cancel appointment?',
        message: "This can't be undone.",
        primaryAction: AppButton(
          label: 'Cancel appointment',
          variant: AppButtonVariant.destructive,
          onPressed: () => cancelled++,
        ),
        secondaryAction: AppButton(
          label: 'Keep appointment',
          variant: AppButtonVariant.text,
          onPressed: () => kept++,
        ),
      ),
    );
    final tile = tester.widget<IconTile>(find.byType(IconTile));
    expect(tile.tone, IconTileTone.danger);
    expect(tile.icon, Icons.warning_amber);
    expect(find.text('Cancel appointment?'), findsOneWidget);
    expect(find.text("This can't be undone."), findsOneWidget);
    expect(
      tester.widget<AppButton>(find.widgetWithText(AppButton, 'Cancel appointment')).variant,
      AppButtonVariant.destructive,
    );
    // Primary on top, left-aligned title.
    expect(tester.getRect(find.text('Cancel appointment')).top,
        lessThan(tester.getRect(find.text('Keep appointment')).top));
    expect(tester.getRect(find.text('Cancel appointment?')).left,
        lessThan(tester.getRect(find.byType(AppDialog)).center.dx - 50));

    await tester.tap(find.text('Cancel appointment'));
    await tester.tap(find.text('Keep appointment'));
    expect((cancelled, kept), (1, 1));
  });

  testWidgets('success: centred title with check mark; close X dismisses', (tester) async {
    final handle = tester.ensureSemantics();
    await _openDialog(
      tester,
      (c) => AppDialog(
        tone: AppDialogTone.success,
        title: 'Appointment booked',
        showClose: true,
        content: const Text('Thu, 23\u00A0Oct\u00A02026'),
        primaryAction: AppButton(label: 'Done', onPressed: () => Navigator.pop(c)),
        secondaryAction: AppButton(label: 'Add to calendar', variant: AppButtonVariant.secondary, onPressed: () {}),
      ),
    );
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.widget<Text>(find.text('Appointment booked')).textAlign, TextAlign.center);
    expect(
      tester.getSemantics(find.text('Appointment booked')),
      matchesSemantics(label: 'Appointment booked', isHeader: true),
    );
    final close = find.bySemanticsLabel('Close');
    expect(close, findsOneWidget);
    final closeSize = tester.getSize(find.byType(IconButton));
    expect(closeSize.width, greaterThanOrEqualTo(48));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    handle.dispose();
  });

  testWidgets('form content with the keyboard open: no overflow, field visible', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await _openDialog(
      tester,
      (c) => AppDialog(
        title: 'Enter real-world length',
        message: 'How long is the line you drew, in centimetres?',
        content: AppTextField(
          controller: controller,
          label: 'Length (cm)',
          errorText: 'Enter a length greater than 0 cm',
          keyboardType: TextInputType.number,
        ),
        primaryAction: AppButton(label: 'OK', onPressed: () {}),
        secondaryAction: AppButton(label: 'Cancel', variant: AppButtonVariant.text, onPressed: () {}),
      ),
      width: 320,
      height: 568,
      textScale: 2.0,
    );
    await tester.ensureVisible(find.byType(EditableText));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    tester.view.viewInsets = FakeViewPadding(bottom: 260 * tester.view.devicePixelRatio);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The field keeps focus (and so the keyboard) when the layout adapts.
    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
    const visibleBottom = 568.0 - 260.0;
    final field = tester.getRect(find.byType(EditableText));
    expect(field.top, greaterThanOrEqualTo(0));
    expect(field.bottom, lessThanOrEqualTo(visibleBottom));
    // With the keyboard open the actions scroll with the content.
    await tester.scrollUntilVisible(
      find.text('Cancel'),
      50,
      scrollable: find.descendant(of: find.byType(AppDialog), matching: find.byType(Scrollable)).first,
    );
    expect(tester.getRect(find.text('Cancel')).bottom, lessThanOrEqualTo(visibleBottom));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('long title and message at 360px, text scale $scale: no overflow', (tester) async {
      await _openDialog(
        tester,
        (c) => AppDialog(
          tone: AppDialogTone.destructive,
          title: 'Remove this wound check and its tissue analysis from your history?',
          message: 'This removes the photo, the measured area and the tissue map. ' * 6,
          primaryAction: AppButton(label: 'Remove check', variant: AppButtonVariant.destructive, onPressed: () {}),
          secondaryAction: AppButton(label: 'Keep check', variant: AppButtonVariant.text, onPressed: () {}),
        ),
        width: 360,
        height: 640,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('renders at natural height in an unbounded parent (gallery preview)', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: [
              AppDialog(
                title: 'Preview',
                message: 'Inline',
                primaryAction: AppButton(label: 'OK', onPressed: () {}),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('OK'), findsOneWidget);
  });
}
