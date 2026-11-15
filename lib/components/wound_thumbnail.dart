import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';

/// Size of a [WoundThumbnail].
enum ThumbSize {
  /// 44: compare rows.
  sm,

  /// 48: check rows.
  md,

  /// 56: Home wound cards.
  lg,
}

/// A small square wound photo (component_inventory.md C21).
///
/// States: loading (tinted + spinner), loaded, error (broken image icon),
/// no image (image icon). Not interactive; rows and cards handle taps.
class WoundThumbnail extends StatelessWidget {
  const WoundThumbnail({
    super.key,
    required this.imageUrl,
    required this.semanticLabel,
    this.size = ThumbSize.md,
    this.cacheKey,
  });

  /// Signed URL of the photo; null or empty shows the "no image" state.
  final String? imageUrl;

  /// e.g. "Wound photo, 14 Oct 2026".
  final String semanticLabel;
  final ThumbSize size;

  /// Stable cache key: the image's **storage path**. Signed URLs carry a new
  /// token on every load, so without a key the cache never hits.
  ///
  /// Only for paths that are **never re-uploaded** (wound images are new
  /// files per check). Never for files saved to a fixed path with upsert,
  /// such as profile photos: the old image would keep showing (decision AG).
  final String? cacheKey;

  double get dimension => switch (size) {
        ThumbSize.sm => 44,
        ThumbSize.md => 48,
        ThumbSize.lg => 56,
      };

  @override
  Widget build(BuildContext context) {
    final d = dimension;
    final url = imageUrl;

    Widget iconState(IconData icon) => ColoredBox(
          color: AppColors.surfaceSubtle,
          child: Center(child: Icon(icon, size: d * 0.45, color: AppColors.textSecondary)),
        );

    final Widget content = (url == null || url.isEmpty)
        ? iconState(Icons.image_outlined)
        : CachedNetworkImage(
            imageUrl: url,
            cacheKey: cacheKey,
            fit: BoxFit.cover,
            placeholder: (_, _) => const ColoredBox(
              color: AppColors.surfaceSubtle,
              child: Center(
                child: SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            errorWidget: (_, _, _) => iconState(Icons.broken_image_outlined),
          );

    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: d,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: AppRadii.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(borderRadius: AppRadii.lgAll, child: content),
        ),
      ),
    );
  }
}
