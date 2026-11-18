import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/widgets/length_input_dialog.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_theme.dart';

void main() {
  /// Opens the dialog the way Reference does and records what it returns.
  Future<List<double?>> open(WidgetTester tester, {double? initial}) async {
    final results = <double?>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => results.add(await showDialog<double>(
              context: context,
              barrierDismissible: false,
              builder: (_) => LengthInputDialog(initialCm: initial),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Enter real-world length'), findsOneWidget);
    return results;
  }

  Future<void> enterAndOk(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byKey(LengthInputDialog.confirmKey));
    await tester.pumpAndSettle();
  }

  testWidgets('empty, letters, 0 and negative show the error and keep the dialog open',
      (tester) async {
    final results = await open(tester);
    for (final input in ['', 'abc', '0', '-2']) {
      await enterAndOk(tester, input);
      expect(find.text(LengthInputDialog.errorText), findsOneWidget, reason: '"$input"');
      expect(find.byIcon(Icons.error_outline), findsOneWidget, reason: 'icon, not colour alone');
      expect(tester.widget<Text>(find.text(LengthInputDialog.errorText)).style!.color,
          AppColors.danger);
      expect(find.text('Enter real-world length'), findsOneWidget, reason: 'dialog stays open');
    }
    expect(results, isEmpty, reason: 'nothing returned yet');
  });

  testWidgets('a valid length clears the error; OK closes and returns it', (tester) async {
    final results = await open(tester);
    await enterAndOk(tester, '0');
    expect(find.text(LengthInputDialog.errorText), findsOneWidget);

    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    expect(find.text(LengthInputDialog.errorText), findsNothing, reason: 'clears on valid input');

    await tester.tap(find.byKey(LengthInputDialog.confirmKey));
    await tester.pumpAndSettle();
    expect(find.text('Enter real-world length'), findsNothing);
    expect(results, [5.0]);
  });

  testWidgets('"2,5" (comma decimal) is accepted; Cancel returns nothing', (tester) async {
    var results = await open(tester);
    await enterAndOk(tester, '2,5');
    expect(results, [2.5]);

    results = await open(tester, initial: 3);
    expect(find.text('3.0'), findsOneWidget, reason: 'previous length pre-filled');
    await tester.tap(find.byWidgetPredicate((w) => w is AppButton && w.label == LengthInputDialog.cancelLabel));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  test('parse: the same > 0 rule as before T-b', () {
    expect(LengthInputDialog.parse('5'), 5);
    expect(LengthInputDialog.parse('2,5'), 2.5);
    expect(LengthInputDialog.parse('0.1'), 0.1);
    for (final bad in ['', 'abc', '0', '-2', ' ']) {
      expect(LengthInputDialog.parse(bad), isNull, reason: '"$bad"');
    }
  });
}
