import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/upload/gallery_photo.dart';

const _jpeg = [0xFF, 0xD8, 0xFF, 0xE1, 0, 0, 0, 0];
const _png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0];
// ISO-BMFF "ftyp" box with brand heic / mif1, as Samsung and Pixel write.
const _heic = [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63];
const _heif = [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70, 0x6D, 0x69, 0x66, 0x31];
const _webp = [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50];

class _Bridge implements AndroidPhotoBridge {
  _Bridge(this.sdk, {this.fail = false});
  final int sdk;
  final bool fail;
  final converted = <String>[];

  @override
  Future<int> sdkInt() async => sdk;

  @override
  Future<String> convertToJpeg(String path) async {
    converted.add(path);
    if (fail) throw PlatformException(code: 'convert_failed', message: 'OutOfMemoryError');
    return '/cache/gallery_1.jpg';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('photoFormatOf', () {
    test('JPEG and PNG by their signatures', () {
      expect(photoFormatOf(_jpeg), PhotoFormat.jpeg);
      expect(photoFormatOf(_png), PhotoFormat.png);
    });
    test('HEIC, HEIF, WebP, empty or truncated → other', () {
      for (final h in [_heic, _heif, _webp, <int>[], [0xFF, 0xD8], _png.sublist(0, 7)]) {
        expect(photoFormatOf(h), PhotoFormat.other, reason: '$h');
      }
    });
  });

  group('prepareGalleryPhoto', () {
    Future<String> prepare(List<int> header, {required bool android, required _Bridge bridge}) =>
        prepareGalleryPhoto('/picked/photo', isAndroid: android, bridge: bridge, readHeader: (_) async => header);

    test('iOS: unchanged, never asks Android (the picker already gives a JPEG)', () async {
      final bridge = _Bridge(36);
      expect(await prepare(_heic, android: false, bridge: bridge), '/picked/photo');
      expect(bridge.converted, isEmpty);
    });

    test('Android, JPEG or PNG: unchanged on every version', () async {
      for (final sdk in [26, 27, 28, 36]) {
        final bridge = _Bridge(sdk);
        expect(await prepare(_jpeg, android: true, bridge: bridge), '/picked/photo');
        expect(await prepare(_png, android: true, bridge: bridge), '/picked/photo');
        expect(bridge.converted, isEmpty);
      }
    });

    test('Android 9+ (API 28+): HEIC, HEIF and WebP re-encoded to JPEG', () async {
      for (final sdk in [28, 34, 36]) {
        for (final h in [_heic, _heif, _webp]) {
          final bridge = _Bridge(sdk);
          expect(await prepare(h, android: true, bridge: bridge), '/cache/gallery_1.jpg');
          expect(bridge.converted, ['/picked/photo']);
        }
      }
    });

    test('Android 8.x (API 26–27): refused, no conversion attempted', () async {
      for (final sdk in [26, 27]) {
        final bridge = _Bridge(sdk);
        await expectLater(prepare(_heic, android: true, bridge: bridge), throwsA(isA<UnsupportedPhotoFormat>()));
        expect(bridge.converted, isEmpty);
      }
    });

    test('a failed conversion (e.g. out of memory) is refused readably', () async {
      final bridge = _Bridge(36, fail: true);
      await expectLater(prepare(_heic, android: true, bridge: bridge), throwsA(isA<UnsupportedPhotoFormat>()));
    });
  });

  test('onConverting runs only when a conversion starts', () async {
    var calls = 0;
    Future<void> run(List<int> header, int sdk) => prepareGalleryPhoto('/p',
            isAndroid: true, bridge: _Bridge(sdk), readHeader: (_) async => header, onConverting: () => calls++)
        .then((_) {}, onError: (_) {});
    await run(_jpeg, 36);
    await run(_heic, 27);
    expect(calls, 0);
    await run(_heic, 28);
    expect(calls, 1);
  });

  test('channel: names and arguments match MainActivity.kt', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      MethodChannelPhotoBridge.channel,
      (call) async {
        calls.add(call);
        return call.method == 'sdkInt' ? 28 : '/cache/out.jpg';
      },
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannelPhotoBridge.channel, null));

    const bridge = MethodChannelPhotoBridge();
    expect(MethodChannelPhotoBridge.channel.name, 'verdasense/photo');
    expect(await bridge.sdkInt(), 28);
    expect(await bridge.convertToJpeg('/a.heic'), '/cache/out.jpg');
    expect(calls.map((c) => c.method), ['sdkInt', 'convertToJpeg']);
    expect(calls.first.arguments, isNull);
    expect((calls.last.arguments as Map)['path'], '/a.heic');
  });
}
