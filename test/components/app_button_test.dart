import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  Finder button() => find.byType(TextButton);
  Finder visual() => find.descendant(of: button(), matching: find.byType(Material)).first;
  RichText label(WidgetTester t) =>
      t.widget<RichText>(find.descendant(of: find.byType(AppButton), matching: find.byType(RichText)).first);

  testWidgets('tap calls onPressed', (tester) async {
    var taps = 0;
    await pumpComponent(tester, AppButton(label: 'Save', onPressed: () => taps++));
    await tester.tap(button());
    expect(taps, 1);
  });

  testWidgets('onPressed null is disabled', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const AppButton(label: 'Save', onPressed: null));
    expect(tester.getSemantics(button()), isSemantics(isButton: true, isEnabled: false));
    expect(label(tester).text.style?.color, AppColors.textDisabled);
    handle.dispose();
  });

  testWidgets('loading: spinner replaces leading, label stays, taps ignored, reads "<label>, loading"',
      (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpComponent(
      tester,
      AppButton(
        label: 'Save',
        isLoading: true,
        leading: const Icon(Icons.save),
        onPressed: () => taps++,
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.save), findsNothing);
    expect(find.textContaining('Save'), findsOneWidget);
    expect(find.bySemanticsLabel('Save, loading'), findsOneWidget);

    await tester.tap(button(), warnIfMissed: false);
    expect(taps, 0);
    // Keeps its enabled colour while loading (not greyed out).
    expect(label(tester).text.style?.color, AppColors.onPrimary);
    handle.dispose();
  });

  testWidgets('regular is at least 50 high; compact is 44 high with a 48 tap target', (tester) async {
    await pumpComponent(tester, const AppButton(label: 'Save', onPressed: _noop));
    expect(tester.getSize(visual()).height, greaterThanOrEqualTo(50));

    await pumpComponent(
      tester,
      const AppButton(label: 'Save', size: AppButtonSize.compact, onPressed: _noop),
    );
    expect(tester.getSize(visual()).height, 44);
    expect(tester.getSize(button()).height, greaterThanOrEqualTo(48));
  });

  testWidgets('long label wraps and the button grows; no overflow', (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 200,
        child: AppButton(
          label: 'Add this appointment to my phone calendar so I get a reminder',
          leading: Icon(Icons.event),
          onPressed: _noop,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(visual()).height, greaterThan(50));
  });

  testWidgets('expand: true fills the width; expand: false hugs the label', (tester) async {
    await pumpComponent(tester, const SizedBox(width: 300, child: AppButton(label: 'Go', onPressed: _noop)));
    expect(tester.getSize(find.byType(AppButton)).width, 300);

    await pumpComponent(
      tester,
      const SizedBox(width: 300, child: Center(child: AppButton(label: 'Go', expand: false, onPressed: _noop))),
    );
    expect(tester.getSize(find.byType(AppButton)).width, lessThan(300));
  });

  testWidgets('each variant uses its foreground token', (tester) async {
    const expected = {
      AppButtonVariant.primary: AppColors.onPrimary,
      AppButtonVariant.secondary: AppColors.primary,
      AppButtonVariant.tonal: AppColors.primaryPressed,
      AppButtonVariant.text: AppColors.primary,
      AppButtonVariant.destructive: AppColors.danger,
    };
    for (final entry in expected.entries) {
      await pumpComponent(tester, AppButton(label: 'X', variant: entry.key, onPressed: _noop));
      await tester.pumpAndSettle(); // button text colour animates between styles
      expect(label(tester).text.style?.color, entry.value, reason: entry.key.name);
    }
  });
}

void _noop() {}
