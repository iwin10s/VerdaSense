import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:verdasense/components/app_button.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Which image of a check a frame or viewer shows (part of its hero tag).
enum WoundImageView { photo, outline, tissueMap, overlay }

/// A hero tag unique per stored file **and** view (decision AO), so two
/// frames on one screen never share a tag, and a frame and its full-screen
/// viewer animate as a pair. For a comparison overlay (no single file), pass
/// both file names joined, e.g. `'$a+$b'`.
String woundImageHeroTag(String fileName, WoundImageView view) => 'wound-image:$fileName:${view.name}';

/// A wound photo, outline or tissue map in a fixed-shape frame
/// (component_inventory.md C28, decision AO).
///
/// - [fit]: `contain` (default) shows the whole image, letterboxed, so an
///   outline is never cropped (measurement views); `cover` fills the frame
///   (list cards).
/// - Error: "Try again" reloads the image and calls [onRetry], which lets the
///   screen fetch fresh signed links (an expired link can't be retried as is).
/// - [cacheKey]: only for wound images, built from the stored file name; a
///   feature that rewrites the file must change the key.
class WoundImageFrame extends StatefulWidget {
  const WoundImageFrame({
    super.key,
    this.imageUrl,
    this.cacheKey,
    this.image,
    this.aspectRatio = 4 / 3,
    this.fit = BoxFit.contain,
    this.cornerLabel,
    required this.semanticLabel,
    this.onTap,
    this.onRetry,
    this.overlay,
    this.caption,
    this.heroTag,
    this.isLoading = false,
  });

  final String? imageUrl;
  final String? cacheKey;

  /// Instead of [imageUrl], e.g. a composited overlay in memory.
  final ImageProvider? image;
  final double aspectRatio;
  final BoxFit fit;

  /// A small label in the top-left corner, e.g. "A · 16 Sep".
  final String? cornerLabel;
  final String semanticLabel;

  /// Opens the full-screen viewer.
  final VoidCallback? onTap;
  final VoidCallback? onRetry;
  final Widget? overlay;
  final Widget? caption;

  /// Pairs the frame with its [FullScreenImageViewer]; build it with
  /// [woundImageHeroTag].
  final String? heroTag;

  /// Shows the same placeholder as while an image downloads, e.g. while the
  /// screen is still fetching the signed link; not tappable.
  final bool isLoading;

  static const String noImageText = 'No image for this view';
  static const String errorText = "The image couldn't be loaded.";

  @override
  State<WoundImageFrame> createState() => _WoundImageFrameState();
}

class _WoundImageFrameState extends State<WoundImageFrame> {
  /// Bumped by "Try again" so the image widget rebuilds and reloads.
  int _attempt = 0;

  void _retry() {
    setState(() => _attempt++);
    widget.onRetry?.call();
  }

  /// Frames shorter than this show the message as an icon only (the text
  /// stays in semantics), so small frames never overflow and text is never
  /// shrunk below 14px.
  static const double compactMessageHeight = 160;

  Widget _message(IconData icon, String text, {bool retry = false}) => ColoredBox(
        color: AppColors.surfaceSubtle,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < compactMessageHeight;
            if (compact) {
              return Semantics(
                label: text,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(child: Icon(icon, color: AppColors.textSecondary)),
                      if (retry)
                        IconButton(
                          tooltip: 'Try again',
                          icon: const Icon(Icons.refresh, color: AppColors.primary),
                          onPressed: _retry,
                        ),
                    ],
                  ),
                ),
              );
            }
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: AppColors.textSecondary),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                    if (retry) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'Try again',
                        variant: AppButtonVariant.tonal,
                        size: AppButtonSize.compact,
                        expand: false,
                        onPressed: _retry,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final url = w.imageUrl;
    final hasImage = !w.isLoading && (w.image != null || (url != null && url.isNotEmpty));

    Widget content;
    if (w.isLoading) {
      // Same look as CachedNetworkImage's placeholder below.
      content = const ColoredBox(
        color: AppColors.surfaceSubtle,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    } else if (!hasImage) {
      content = _message(Icons.image_outlined, WoundImageFrame.noImageText);
    } else if (w.image != null) {
      content = Image(
        image: w.image!,
        fit: w.fit,
        errorBuilder: (_, _, _) => _message(Icons.broken_image_outlined, WoundImageFrame.errorText, retry: true),
      );
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          // Decode at the size shown, not the full photo resolution.
          final dpr = MediaQuery.devicePixelRatioOf(context);
          final width = constraints.maxWidth.isFinite ? (constraints.maxWidth * dpr).round() : null;
          return CachedNetworkImage(
            key: ValueKey('${w.cacheKey ?? url}#$_attempt'),
            imageUrl: url!,
            cacheKey: w.cacheKey,
            fit: w.fit,
            width: double.infinity,
            height: double.infinity,
            memCacheWidth: width,
            placeholder: (_, _) => const ColoredBox(
              color: AppColors.surfaceSubtle,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            errorWidget: (_, _, _) =>
                _message(Icons.broken_image_outlined, WoundImageFrame.errorText, retry: true),
          );
        },
      );
    }

    final frame = AspectRatio(
      aspectRatio: w.aspectRatio,
      child: ClipRRect(
        borderRadius: AppRadii.lgAll,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: AppColors.surfaceSubtle,
              child: w.heroTag != null && hasImage ? Hero(tag: w.heroTag!, child: content) : content,
            ),
            ?w.overlay,
            if (w.cornerLabel != null)
              Positioned(
                top: AppSpacing.sm,
                left: AppSpacing.sm,
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.9),
                      borderRadius: AppRadii.smAll,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
                      child: Text(
                        w.cornerLabel!,
                        style: AppTypography.labelSm.copyWith(color: AppColors.textHeading),
                      ),
                    ),
                  ),
                ),
              ),
            if (w.onTap != null && hasImage)
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: w.onTap),
              ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          image: true,
          button: w.onTap != null && hasImage,
          label: w.semanticLabel,
          hint: w.onTap != null && hasImage ? 'Opens full screen' : null,
          child: frame,
        ),
        if (w.caption != null) ...[
          const SizedBox(height: AppSpacing.sm),
          w.caption!,
        ],
      ],
    );
  }
}
