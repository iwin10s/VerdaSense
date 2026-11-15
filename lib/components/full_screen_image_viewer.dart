import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:verdasense/components/app_button.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// A full-screen, zoomable image page (component_inventory.md C29,
/// decision AO): pinch 1–5×, double-tap 2× and back, 48pt "Close" inside the
/// safe area, decoded at screen size × 2 to keep memory down.
class FullScreenImageViewer extends StatefulWidget {
  const FullScreenImageViewer({
    super.key,
    this.imageUrl,
    this.cacheKey,
    this.image,
    required this.heroTag,
    this.title,
  });

  final String? imageUrl;
  final String? cacheKey;
  final ImageProvider? image;
  final String heroTag;

  /// e.g. "Tissue map, 14 Oct 2026"; also read by screen readers.
  final String? title;

  static const String closeLabel = 'Close';
  static const double minScale = 1;
  static const double maxScale = 5;
  static const double doubleTapScale = 2;

  /// Decoded width for a screen [width] at [dpr]: enough to stay sharp at
  /// 2×, without decoding a 4000-pixel photo in full.
  static int decodeWidth(double width, double dpr) => (width * dpr * 2).round();

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  final _controller = TransformationController();
  TapDownDetails? _doubleTap;
  int _attempt = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_controller.value.getMaxScaleOnAxis() > 1.01) {
      _controller.value = Matrix4.identity();
      return;
    }
    final p = _doubleTap?.localPosition ?? Offset.zero;
    const s = FullScreenImageViewer.doubleTapScale;
    _controller.value = Matrix4.identity()
      ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  Widget _error() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.broken_image_outlined, color: AppColors.onPrimary),
            const SizedBox(height: AppSpacing.sm),
            Text("The image couldn't be loaded.",
                style: AppTypography.bodyMd.copyWith(color: AppColors.onPrimary)),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Try again',
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.compact,
              expand: false,
              onPressed: () => setState(() => _attempt++),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    final Widget image = w.image != null
        ? Image(image: w.image!, fit: BoxFit.contain, errorBuilder: (_, _, _) => _error())
        : (w.imageUrl == null || w.imageUrl!.isEmpty)
            ? _error()
            : CachedNetworkImage(
                key: ValueKey('${w.cacheKey ?? w.imageUrl}#$_attempt'),
                imageUrl: w.imageUrl!,
                cacheKey: w.cacheKey,
                fit: BoxFit.contain,
                memCacheWidth: FullScreenImageViewer.decodeWidth(size.width, dpr),
                placeholder: (_, _) =>
                    const Center(child: CircularProgressIndicator(color: AppColors.onPrimary)),
                errorWidget: (_, _, _) => _error(),
              );

    return Scaffold(
      backgroundColor: AppColors.scrimBase,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                image: true,
                label: w.title ?? 'Wound image',
                child: GestureDetector(
                  onDoubleTapDown: (d) => _doubleTap = d,
                  onDoubleTap: _toggleZoom,
                  child: InteractiveViewer(
                    transformationController: _controller,
                    minScale: FullScreenImageViewer.minScale,
                    maxScale: FullScreenImageViewer.maxScale,
                    child: Center(child: Hero(tag: w.heroTag, child: image)),
                  ),
                ),
              ),
            ),
            Positioned(
              top: AppSpacing.xs,
              left: AppSpacing.xs,
              right: AppSpacing.xs,
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: AppSpacing.minTouchTarget,
                    child: IconButton(
                      tooltip: FullScreenImageViewer.closeLabel,
                      icon: const Icon(Icons.close, color: AppColors.onPrimary),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  if (w.title != null)
                    Expanded(
                      child: ExcludeSemantics(
                        child: Text(
                          w.title!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleMd.copyWith(color: AppColors.onPrimary),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
