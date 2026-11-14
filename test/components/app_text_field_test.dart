import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  Widget field({
    TextEditingController? controller,
    String label = 'Email',
    AppTextFieldKind kind = AppTextFieldKind.text,
    String? errorText,
    String? Function(String?)? validator,
    bool enabled = true,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    VoidCallback? onTap,
    Widget? labelTrailing,
  }) =>
      Padding(
        padding: const EdgeInsets.all(20),
        child: AppTextField(
          controller: controller ?? TextEditingController(),
          label: label,
          kind: kind,
          errorText: errorText,
          validator: validator,
          enabled: enabled,
          readOnly: readOnly,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          onTap: onTap,
          labelTrailing: labelTrailing,
        ),
      );

  testWidgets('label is shown above the field and names the field for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, field());
    final labelRect = tester.getRect(find.text('Email'));
    final fieldRect = tester.getRect(find.byType(TextField));
    expect(labelRect.bottom, lessThanOrEqualTo(fieldRect.top));
    expect(tester.getSemantics(find.byType(TextField)), isSemantics(label: 'Email', isTextField: true));
    handle.dispose();
  });

  testWidgets('typing fires onChanged; submit fires onSubmitted', (tester) async {
    String? changed;
    String? submitted;
    await pumpComponent(tester, field(onChanged: (v) => changed = v, onSubmitted: (v) => submitted = v));
    await tester.enterText(find.byType(TextField), 'a@b.com');
    expect(changed, 'a@b.com');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, 'a@b.com');
  });

  testWidgets('password is hidden by default and the eye toggle shows it', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpComponent(tester, field(label: 'Password', kind: AppTextFieldKind.password));
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
    expect(tester.getSemantics(find.bySemanticsLabel('Show password')), isSemantics(isButton: true));

    await tester.tap(find.bySemanticsLabel('Show password'));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
    expect(find.bySemanticsLabel('Hide password'), findsOneWidget);
    expect(tester.getSize(find.byType(IconButton)).height, greaterThanOrEqualTo(48));
    handle.dispose();
  });

  testWidgets('errorText shows an icon and text, and a danger border', (tester) async {
    await pumpComponent(tester, field(errorText: 'Incorrect email or password'));
    expect(find.text('Incorrect email or password'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    final decorator = tester.widget<InputDecorator>(find.byType(InputDecorator));
    expect(decorator.decoration.errorBorder, isA<OutlineInputBorder>());
    expect((decorator.decoration.errorText ?? decorator.decoration.error) != null, isTrue);
    final text = tester.widget<Text>(find.text('Incorrect email or password'));
    expect(text.style?.color, AppColors.danger);
  });

  testWidgets('validator error looks the same after Form.validate()', (tester) async {
    final key = GlobalKey<FormState>();
    await pumpComponent(
      tester,
      Form(
        key: key,
        child: field(validator: (v) => (v == null || v.isEmpty) ? 'Enter your email' : null),
      ),
    );
    expect(find.text('Enter your email'), findsNothing);
    key.currentState!.validate();
    await tester.pump();
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('disabled cannot be edited; read-only still reports taps', (tester) async {
    await pumpComponent(tester, field(enabled: false));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

    var taps = 0;
    await pumpComponent(tester, field(readOnly: true, onTap: () => taps++));
    expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    await tester.tap(find.byType(TextField));
    expect(taps, 1);
  });

  testWidgets('labelTrailing is rendered and tappable', (tester) async {
    var taps = 0;
    await pumpComponent(
      tester,
      field(
        label: 'Password',
        kind: AppTextFieldKind.password,
        labelTrailing: TextButton(onPressed: () => taps++, child: const Text('Forgot password?')),
      ),
    );
    await tester.tap(find.text('Forgot password?'));
    expect(taps, 1);
  });

  testWidgets('labelTrailing does not overflow at 360px and text scale 2.0', (tester) async {
    await pumpComponent(
      tester,
      field(
        label: 'Password',
        kind: AppTextFieldKind.password,
        labelTrailing: TextButton(onPressed: () {}, child: const Text('Forgot password?')),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('Forgot password?')).right, lessThanOrEqualTo(360));
  });
}
