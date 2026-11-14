import 'package:flutter/material.dart';

import 'package:verdasense/components/app_button.dart';
import 'package:verdasense/components/icon_tile.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// What a [StateView] shows (component_inventory.md C6).
enum StateViewKind { loading, empty, error }

/// [inline] sits within content; [fullPage] fills the screen.
enum StateViewLayout { inline, fullPage }

/// Loading, empty and error states (C6).
///
/// Never draws its own card; wrap it in AppCard when a card is wanted.
/// `fullPage` fills the height when it is bounded and uses its natural
/// height when unbounded (e.g. inside a ListView), so it never throws.
class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.kind,
    required this.title,
    this.layout = StateViewLayout.inline,
    this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.details,
  });

  final StateViewKind kind;
  final String title;
  final StateViewLayout layout;
  final String? message;

  /// Defaults: empty → inbox_outlined, error → error_outline.
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// Extra content under the message, e.g. an InfoBanner tip.
  final Widget? details;

  bool get _fullPage => layout == StateViewLayout.fullPage;
  bool get _hasPrimary =>
      kind != StateViewKind.loading && actionLabel != null && onAction != null;
  bool get _hasSecondary =>
      kind != StateViewKind.loading &&
      secondaryActionLabel != null &&
      onSecondaryAction != null;

  @override
  Widget build(BuildContext context) {
    final body = _body();
    final actions = _actions();

    final Widget view = _fullPage
        ? LayoutBuilder(
            builder: (context, constraints) {
              if (!constraints.hasBoundedHeight) {
                // Unbounded (inside a scroll view): natural height.
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      body,
                      if (actions != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        actions,
                      ],
                    ],
                  ),
                );
              }
              // Bounded: fill it, content centred, actions at the bottom.
              return SizedBox(
                height: constraints.maxHeight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.lg,
                          ),
                          child: body,
                        ),
                      ),
                    ),
                    if (actions != null) ...[
                      actions,
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ],
                ),
              );
            },
          )
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 140),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    body,
                    if (actions != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      actions,
                    ],
                  ],
                ),
              ),
            ),
          );

    return Semantics(
      liveRegion: kind != StateViewKind.empty,
      container: true,
      child: view,
    );
  }

  Widget _body() {
    final titleStyle =
        (_fullPage ? AppTypography.headlineMd : AppTypography.titleMd).copyWith(
          color: AppColors.textHeading,
        );

    final Widget leading = switch (kind) {
      StateViewKind.loading => const SizedBox.square(
        dimension: 32,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
      StateViewKind.empty => IconTile(
        icon: icon ?? Icons.inbox_outlined,
        size: _fullPage ? IconTileSize.xl : IconTileSize.lg,
        tone: IconTileTone.neutral,
      ),
      StateViewKind.error => IconTile(
        icon: icon ?? Icons.error_outline,
        size: _fullPage ? IconTileSize.xl : IconTileSize.lg,
        tone: IconTileTone.warning,
      ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: kind != StateViewKind.loading,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: kind == StateViewKind.loading
                ? AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)
                : titleStyle,
          ),
        ),
        if (message != null && kind != StateViewKind.loading) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (details != null && kind != StateViewKind.loading) ...[
          const SizedBox(height: AppSpacing.md),
          details!,
        ],
      ],
    );
  }

  Widget? _actions() {
    if (!_hasPrimary && !_hasSecondary) return null;
    final expand = _fullPage;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: expand
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        if (_hasPrimary)
          AppButton(label: actionLabel!, onPressed: onAction, expand: expand),
        if (_hasPrimary && _hasSecondary) const SizedBox(height: AppSpacing.xs),
        if (_hasSecondary)
          AppButton(
            label: secondaryActionLabel!,
            onPressed: onSecondaryAction,
            variant: AppButtonVariant.text,
            expand: expand,
          ),
      ],
    );
  }
}
