/// Gallery photos on Android (decision AV). Android hands over the picked
/// file unchanged, so HEIC/HEIF or WebP would reach the analysis Space,
/// which reads only JPEG and PNG reliably. On Android 9+ (API 28) such
/// photos are re-encoded to a full-size JPEG with the EXIF orientation
/// applied to the pixels (MainActivity.kt, ImageDecoder). Below that,
/// they're refused with a readable message. iOS already converts (image_picker
/// hands over a full-size JPEG), so it's left alone.
library;

import 'dart:io';

import 'package:flutter/services.dart';

/// What the first bytes of a file say it is.
enum PhotoFormat { jpeg, png, other }

PhotoFormat photoFormatOf(List<int> header) {
  if (header.length >= 3 && header[0] == 0xFF && header[1] == 0xD8 && header[2] == 0xFF) return PhotoFormat.jpeg;
  const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (header.length >= png.length) {
    var match = true;
    for (var i = 0; i < png.length; i++) {
      if (header[i] != png[i]) match = false;
    }
    if (match) return PhotoFormat.png;
  }
  return PhotoFormat.other;
}

/// The photo can't be used (format not supported here, or conversion failed).
class UnsupportedPhotoFormat implements Exception {
  const UnsupportedPhotoFormat();
}

/// Android 9 (Pie): ImageDecoder, which decodes HEIF and applies EXIF orientation.
const int kMinSdkForConversion = 28;

/// The Android side of the conversion.
abstract class AndroidPhotoBridge {
  Future<int> sdkInt();

  /// Re-encodes [path] as a full-size upright JPEG; returns the new path.
  Future<String> convertToJpeg(String path);
}

class MethodChannelPhotoBridge implements AndroidPhotoBridge {
  const MethodChannelPhotoBridge();

  static const MethodChannel channel = MethodChannel('verdasense/photo');

  @override
  Future<int> sdkInt() async => (await channel.invokeMethod<int>('sdkInt'))!;

  @override
  Future<String> convertToJpeg(String path) async =>
      (await channel.invokeMethod<String>('convertToJpeg', {'path': path}))!;
}

Future<List<int>> _readHeader(String path) async {
  final file = await File(path).open();
  try {
    return await file.read(16);
  } finally {
    await file.close();
  }
}

/// Returns a path the rest of the flow can use, or throws
/// [UnsupportedPhotoFormat]. JPEG and PNG pass through unchanged everywhere.
/// [onConverting] runs just before a conversion starts (to show progress);
/// it doesn't run when nothing needs converting.
Future<String> prepareGalleryPhoto(
  String path, {
  required bool isAndroid,
  AndroidPhotoBridge bridge = const MethodChannelPhotoBridge(),
  Future<List<int>> Function(String path) readHeader = _readHeader,
  void Function()? onConverting,
}) async {
  if (!isAndroid) return path;
  if (photoFormatOf(await readHeader(path)) != PhotoFormat.other) return path;
  if (await bridge.sdkInt() < kMinSdkForConversion) throw const UnsupportedPhotoFormat();
  onConverting?.call();
  try {
    return await bridge.convertToJpeg(path);
  } on PlatformException {
    throw const UnsupportedPhotoFormat();
  }
}
