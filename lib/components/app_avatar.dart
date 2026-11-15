import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Size of an [AppAvatar].
enum AvatarSize {
  /// 40: top bar.
  sm,

  /// 80: Profile header.
  lg,
}

/// A person's photo, initials or a person icon (component_inventory.md C19).
///
/// Shows [image] when there is one, else the initials of [name]
/// ([initialsOf]), else a person icon; a photo that fails to load falls back
/// the same way.
///
/// **Caching:** profile photos are saved to a fixed storage path with
/// upsert, so caching them by path alone would keep showing an old photo
/// after a change. AppAvatar takes a plain [ImageProvider] and never sets a
/// cache key; if a screen adds one, it must include an update timestamp
/// (decision AG).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    this.name,
    this.image,
    this.size = AvatarSize.sm,
    this.onTap,
    this.semanticLabel,
    this.onChangePhoto,
  });

  final String? name;
  final ImageProvider? image;
  final AvatarSize size;

  /// Makes the avatar a button (e.g. top bar → Profile), with a 48px tap
  /// area.
  final VoidCallback? onTap;

  /// Screen-reader label when tappable, e.g. "Profile".
  final String? semanticLabel;

  /// [AvatarSize.lg] only: shows a camera badge ("Change profile photo").
  final VoidCallback? onChangePhoto;

  static const String changePhotoLabel = 'Change profile photo';

  double get diameter => size == AvatarSize.sm ? 40 : 80;

  @override
  Widget build(BuildContext context) {
    final d = diameter;
    final initials = initialsOf(name);

    Widget fallback() => DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surfaceSelected,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: initials == null
                ? Icon(Icons.person, size: d * 0.5, color: AppColors.primaryPressed)
                : MediaQuery.withNoTextScaling(
                    // The circle is a fixed size; the initials scale with it.
                    child: Text(
                      initials,
                      style: (size == AvatarSize.sm
                              ? AppTypography.labelMd
                              : AppTypography.headlineMd)
                          .copyWith(color: AppColors.primaryPressed),
                    ),
                  ),
          ),
        );

    // The circle itself is decorative; the badge and the tappable wrapper
    // carry the semantics.
    Widget avatar = ExcludeSemantics(child: SizedBox.square(
      dimension: d,
      child: ClipOval(
        child: image == null
            ? fallback()
            : Image(
                image: image!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              ),
      ),
    ));

    if (size == AvatarSize.lg && onChangePhoto != null) {
      avatar = Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: -10,
            bottom: -10,
            child: Semantics(
              button: true,
              label: changePhotoLabel,
              excludeSemantics: true,
              child: InkResponse(
                onTap: onChangePhoto,
                radius: AppSpacing.minTouchTarget / 2,
                child: const SizedBox.square(
                  dimension: AppSpacing.minTouchTarget,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 28,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.photo_camera, size: 16, color: AppColors.onPrimary),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (onTap == null) return avatar;
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: AppSpacing.minTouchTarget / 2,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: avatar),
        ),
      ),
    );
  }
}
