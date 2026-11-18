import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';

/// Set scale's "Enter real-world length" dialog (Batch T-b, decision AK;
/// restyled to AppDialog + AppTextField, decision AU).
///
/// Pops with the entered length (> 0, "," accepted as the decimal mark), or
/// null on Cancel. Invalid input shows "Enter a length greater than 0 cm"
/// with an icon and keeps the dialog open. The rule is unchanged.
class LengthInputDialog extends StatefulWidget {
  const LengthInputDialog({super.key, this.initialCm});

  final double? initialCm;

  static const String title = 'Enter real-world length';
  static const String message = 'How long is the line you drew, in centimetres?';
  static const String fieldLabel = 'Length (cm)';
  static const String confirmLabel = 'Use this length';
  static const String cancelLabel = 'Cancel';
  static const String errorText = 'Enter a length greater than 0 cm';

  /// Stable keys for the measurement regression guard; keep through restyles.
  static const Key fieldKey = ValueKey('length-field');
  static const Key confirmKey = ValueKey('length-confirm');

  /// A length > 0, else null.
  static double? parse(String text) {
    final val = double.tryParse(text.replaceAll(',', '.'));
    return (val != null && val > 0) ? val : null;
  }

  @override
  State<LengthInputDialog> createState() => _LengthInputDialogState();
}

class _LengthInputDialogState extends State<LengthInputDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialCm?.toString() ?? "");
  bool _invalid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final val = LengthInputDialog.parse(_controller.text);
    if (val == null) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, val);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: LengthInputDialog.title,
      message: LengthInputDialog.message,
      content: AppTextField(
        key: LengthInputDialog.fieldKey,
        controller: _controller,
        label: LengthInputDialog.fieldLabel,
        // Icon + text (AppTextField), so the error isn't shown by colour alone.
        errorText: _invalid ? LengthInputDialog.errorText : null,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.done,
        onChanged: (text) {
          // Clears as soon as the input is valid.
          if (_invalid && LengthInputDialog.parse(text) != null) {
            setState(() => _invalid = false);
          }
        },
        onSubmitted: (_) => _confirm(),
      ),
      primaryAction: AppButton(
        key: LengthInputDialog.confirmKey,
        label: LengthInputDialog.confirmLabel,
        onPressed: _confirm,
      ),
      secondaryAction: AppButton(
        label: LengthInputDialog.cancelLabel,
        variant: AppButtonVariant.text,
        onPressed: () => Navigator.pop(context),
      ),
    );
  }
}
