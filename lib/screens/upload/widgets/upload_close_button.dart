import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/upload_flow.dart';

/// The X on every upload step (decision AE-2): cancels the whole flow and
/// returns to the tab it was opened from. Once a photo has been chosen it
/// first asks "Discard this wound check?". The back arrow still goes to the
/// previous step. 48×48; fits MyAppBar actions without changing its height.
class UploadCloseButton extends StatelessWidget {
  const UploadCloseButton({super.key});

  static const String semanticLabel = 'Cancel wound check';

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => cancelUploadFlow(context),
      icon: const Icon(Icons.close, semanticLabel: semanticLabel),
    );
  }
}

/// Closes every upload step. Asks first when a photo has been chosen.
Future<void> cancelUploadFlow(BuildContext context) async {
  final hasPhoto = context.read<UploadBloc>().state.imageFile != null;
  if (hasPhoto) {
    final discard = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        tone: AppDialogTone.destructive,
        title: 'Discard this wound check?',
        primaryAction: AppButton(
          label: 'Discard',
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
        secondaryAction: AppButton(
          label: 'Keep editing',
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.pop(dialogContext, false),
        ),
      ),
    );
    if (discard != true || !context.mounted) return;
  }
  final navigator = Navigator.of(context);
  navigator.popUntil((route) => route.settings.name == kUploadFlowRoute);
  navigator.pop();
}
