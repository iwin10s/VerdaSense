import 'package:flutter/material.dart';

import 'package:verdasense/components/icon_tile.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Tone of an [AppDialog] (component_inventory.md C13).
enum AppDialogTone {
  /// Left-aligned, no icon.
  standard,

  /// Centred, with a check circle (e.g. "Appointment booked").
  success,

  /// Left-aligned, with a danger warning tile. Pair it with a destructive
  /// [AppButton] whose label names the action.
  destructive,
}

/// Opens [builder] (usually an [AppDialog]) as a modal dialog.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
  );
}

/// The app's dialog (C13). Replaces every `AlertDialog`.
///
/// Layout: title, [message] and [content] scroll (with a visible scrollbar)
/// and the actions stay pinned at the bottom, so long terms never push the
/// buttons off screen. While the keyboard is open the whole dialog scrolls,
/// actions included, so a field keeps room on small phones. Actions are
/// stacked full width, primary on top.
///
/// Ephemeral state: the scroll controller only. Form state (e.g. a terms
/// checkbox) stays in the screen.
class AppDialog extends StatefulWidget {
  const AppDialog({
    super.key,
    required this.title,
    this.tone = AppDialogTone.standard,
    this.message,
    this.content,
    this.primaryAction,
    this.secondaryAction,
    this.showClose = false,
  });

  final String title;
  final AppDialogTone tone;
  final String? message;

  /// Summary box, text field, checkbox row, long terms…
  final Widget? content;

  /// Usually a primary (or destructive) [AppButton].
  final Widget? primaryAction;

  /// Usually a text or secondary [AppButton]. Shown below [primaryAction].
  final Widget? secondaryAction;

  /// Shows a 48px close button ("Close") that pops the dialog.
  final bool showClose;

  static const String closeLabel = 'Close';
  static const double _maxWidth = 400;

  @override
  State<AppDialog> createState() => _AppDialogState();
}

class _AppDialogState extends State<AppDialog> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _centred => widget.tone == AppDialogTone.success;

  Widget _scrolling(Widget child) => Scrollbar(
    controller: _scroll,
    thumbVisibility: true,
    child: SingleChildScrollView(controller: _scroll, child: child),
  );

  @override
  Widget build(BuildContext context) {
    // Read above the Dialog, which removes view insets for its child.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final align = _centred ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = _centred ? TextAlign.center : TextAlign.start;

    final header = Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.tone == AppDialogTone.success) ...[
          const _SuccessMark(),
          const SizedBox(height: AppSpacing.smd),
        ],
        if (widget.tone == AppDialogTone.destructive) ...[
          const IconTile(
            icon: Icons.warning_amber,
            size: IconTileSize.md,
            tone: IconTileTone.danger,
          ),
          const SizedBox(height: AppSpacing.smd),
        ],
        Padding(
          // Keep a left-aligned title clear of the close button.
          padding: EdgeInsets.only(
            right: widget.showClose && !_centred ? AppSpacing.xl : 0,
          ),
          child: Semantics(
            header: true,
            child: Text(
              widget.title,
              textAlign: textAlign,
              style: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
            ),
          ),
        ),
      ],
    );

    final hasBody = widget.message != null || widget.content != null;
    final body = Column(
      crossAxisAlignment: _centred ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.message != null)
          Text(
            widget.message!,
            textAlign: textAlign,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
          ),
        if (widget.message != null && widget.content != null)
          const SizedBox(height: AppSpacing.md),
        if (widget.content != null) widget.content!,
      ],
    );

    final hasActions = widget.primaryAction != null || widget.secondaryAction != null;
    final actions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.primaryAction != null) widget.primaryAction!,
        if (widget.primaryAction != null && widget.secondaryAction != null)
          const SizedBox(height: AppSpacing.sm),
        if (widget.secondaryAction != null) widget.secondaryAction!,
      ],
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageMargin,
        vertical: AppSpacing.lg,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppDialog._maxWidth),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final top = Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      if (hasBody) ...[
                        const SizedBox(height: AppSpacing.sm),
                        body,
                      ],
                    ],
                  );
                  final bottom = [
                    if (hasActions) ...[
                      const SizedBox(height: AppSpacing.lg),
                      actions,
                    ],
                  ];
                  // One stable tree, so a focused field keeps its state when
                  // the keyboard opens. Normally the actions are pinned below
                  // the scrolling part; while the keyboard is open they move
                  // inside it, so the field has room on small phones.
                  final scrolling = _scrolling(
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [top, if (keyboardOpen) ...bottom],
                    ),
                  );
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Unbounded (e.g. a gallery preview in a list): natural height.
                      if (constraints.hasBoundedHeight) Flexible(child: scrolling) else scrolling,
                      if (!keyboardOpen) ...bottom,
                    ],
                  );
                },
              ),
            ),
            if (widget.showClose)
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: AppSpacing.minTouchTarget,
                    height: AppSpacing.minTouchTarget,
                  ),
                  icon: const Icon(
                    Icons.close,
                    size: 20,
                    color: AppColors.textSecondary,
                    semanticLabel: AppDialog.closeLabel,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 56px light circle holding a 40px primary circle with a check.
class _SuccessMark extends StatelessWidget {
  const _SuccessMark();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: SizedBox.square(
        dimension: 56,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surfaceSelected,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: SizedBox.square(
              dimension: 40,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check, size: 24, color: AppColors.onPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
