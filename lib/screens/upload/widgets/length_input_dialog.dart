import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Reference's "Enter real-world length" dialog (Batch T-b, decision AK).
///
/// Pops with the entered length (> 0, "," accepted as the decimal mark), or
/// null on Cancel. Invalid input shows "Enter a length greater than 0 cm"
/// with an icon and keeps the dialog open. Same look and rule as before T-b;
/// only the error message is new.
class LengthInputDialog extends StatefulWidget {
  const LengthInputDialog({super.key, this.initialCm});

  final double? initialCm;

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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Enter real-world length"),
      content: TextField(
        key: LengthInputDialog.fieldKey,
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (text) {
          // Clears as soon as the input is valid.
          if (_invalid && LengthInputDialog.parse(text) != null) {
            setState(() => _invalid = false);
          }
        },
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: "Length (cm)",
          // Icon + text, so the error isn't shown by colour alone.
          error: _invalid
              ? Row(
                  children: [
                    const Icon(Icons.error_outline, size: 18, color: AppColors.danger),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        LengthInputDialog.errorText,
                        style: AppTypography.labelMd.copyWith(color: AppColors.danger),
                      ),
                    ),
                  ],
                )
              : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        ElevatedButton(
          key: LengthInputDialog.confirmKey,
          onPressed: () {
            final val = LengthInputDialog.parse(_controller.text);
            if (val == null) {
              setState(() => _invalid = true);
              return;
            }
            Navigator.pop(context, val);
          },
          child: const Text("OK"),
        ),
      ],
    );
  }
}
