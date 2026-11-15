import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';

/// Removes cached photos when a session ends, so wound and profile photos
/// don't stay on a shared phone after signing out (backlog; R2).
///
/// Clears the disk cache used by `cached_network_image` (where
/// `WoundThumbnail.cacheKey` stores wound photos) and Flutter's in-memory
/// image cache. Errors are swallowed: sign-out must never fail because of
/// this.
Future<void> clearCachedImages() async {
  final memory = PaintingBinding.instance.imageCache;
  memory.clear();
  memory.clearLiveImages();
  try {
    await CachedNetworkImageProvider.defaultCacheManager.emptyCache();
  } catch (_) {
    // Nothing cached yet, or the cache folder is unavailable.
  }
}
