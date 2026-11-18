import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('shows "STEP 2 OF 4", the label and the progress; one screen-reader node', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, const StepProgressHeader(step: 2, totalSteps: 4, stepLabel: 'Set scale'));
    expect(find.text('STEP 2 OF 4'), findsOneWidget);
    expect(find.text('Set scale'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.5);
    expect(find.bySemanticsLabel('Step 2 of 4, Set scale'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('first and last steps', (tester) async {
    await pumpComponent(tester, const StepProgressHeader(step: 1, totalSteps: 4, stepLabel: 'Choose'));
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.25);
    await pumpComponent(tester, const StepProgressHeader(step: 4, totalSteps: 4, stepLabel: 'Analyse'));
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 1.0);
  });

  testWidgets('a long label wraps at 360pt, text scale 2.0 (no overflow, not truncated)', (tester) async {
    const long = 'Mark the wound and every other region you want measured';
    await pumpComponent(
      tester,
      const StepProgressHeader(step: 3, totalSteps: 4, stepLabel: long),
      width: 360,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.text(long)).overflow, isNot(TextOverflow.ellipsis));
  });
}
