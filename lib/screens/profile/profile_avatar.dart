import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';

/// The profile photo: a just-picked file (while it uploads), else the signed
/// URL. Cached by URL only, **never with a cacheKey**: profile photos are
/// upserted to a fixed storage path (decision AG).
ImageProvider? profileAvatarImage(ProfileState profile) {
  final local = profile.localImagePath;
  if (local != null) return FileImage(File(local));
  final url = profile.profileImageUrl;
  if (url != null && url.isNotEmpty) return CachedNetworkImageProvider(url);
  return null;
}
