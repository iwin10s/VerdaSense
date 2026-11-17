import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wound_repository/wound_repository.dart';

const _base = 'https://example.supabase.co/storage/v1';

/// Records each batch; files in [missing] come back the way storage_client
/// 2.4.1 returns them (no token, "…null").
class _FakeSigner {
  final List<List<String>> batches = [];
  Set<String> missing = {};
  bool fail = false;

  Future<List<SignedUrl>> call(List<String> paths, int expiresIn) async {
    batches.add(paths);
    expect(expiresIn, SupabaseWoundsRepo.signedUrlSeconds, reason: 'expiry unchanged');
    if (fail) throw Exception('offline');
    return [
      for (final p in paths)
        SignedUrl(path: p, signedUrl: missing.contains(p) ? '${_base}null' : '$_base/object/sign/wound-images/$p?token=t'),
    ];
  }
}

Map<String, dynamic> _row(String name, {String user = 'u1', String? site}) => {
      'user_id': user,
      'image_url': name,
      'bounding_boxes': <dynamic>[],
      'created_at': '2026-11-01T10:00:00Z',
      'wound_type': site,
    };

void main() {
  late _FakeSigner signer;
  late SupabaseWoundsRepo repo;

  setUp(() {
    signer = _FakeSigner();
    repo = SupabaseWoundsRepo(
      SupabaseClient('https://example.supabase.co', 'anon'),
      baseUrl: 'https://space.test',
      signPaths: signer.call,
    );
  });

  test('expiry is still 7 days', () {
    expect(SupabaseWoundsRepo.signedUrlSeconds, 60 * 60 * 24 * 7);
  });

  test('layer paths match the stored file names', () {
    expect(SupabaseWoundsRepo.layerPath('u1', 'a.jpg', WoundLayer.photo), 'u1/original_wound/a.jpg');
    expect(SupabaseWoundsRepo.layerPath('u1', 'a.jpg', WoundLayer.outline), 'u1/overlay_wound/a.jpg_overlay.webp');
    expect(SupabaseWoundsRepo.layerPath('u1', 'a.jpg', WoundLayer.tissueMap),
        'u1/tissue_classification/a.jpg_tissue.webp');
    expect(SupabaseWoundsRepo.layerPath('u1', 'a.jpg', WoundLayer.mask), 'u1/segmentation_mask/a.jpg_mask.webp');
  });

  group('mapSignedUrls', () {
    test('a link with token= is kept; one without (missing file) is null', () {
      final map = SupabaseWoundsRepo.mapSignedUrls(['a', 'b'], [
        const SignedUrl(path: 'a', signedUrl: '$_base/object/sign/wound-images/a?token=t'),
        const SignedUrl(path: 'b', signedUrl: '${_base}null'),
      ]);
      expect(map['a'], endsWith('?token=t'));
      expect(map['b'], isNull);
    });

    test('pairs by path even when the order differs', () {
      final map = SupabaseWoundsRepo.mapSignedUrls(['a', 'b'], [
        const SignedUrl(path: 'b', signedUrl: 'https://x/b?token=2'),
        const SignedUrl(path: 'a', signedUrl: 'https://x/a?token=1'),
      ]);
      expect(map, {'a': 'https://x/a?token=1', 'b': 'https://x/b?token=2'});
    });

    test('an empty path (storage_client fallback) pairs by position', () {
      final map = SupabaseWoundsRepo.mapSignedUrls(['a', 'b'], [
        const SignedUrl(path: 'a', signedUrl: 'https://x/a?token=1'),
        const SignedUrl(path: '', signedUrl: '${_base}null'),
      ]);
      expect(map, {'a': 'https://x/a?token=1', 'b': null});
    });

    test('a path with no result at all is null', () {
      expect(SupabaseWoundsRepo.mapSignedUrls(['a'], const []), {'a': null});
    });
  });

  group('wound list (getWounds rows)', () {
    test('24 checks: one request, photos only', () async {
      final checks = await repo.checksFromRecords([for (var i = 0; i < 24; i++) _row('$i.jpg')]);
      expect(signer.batches, hasLength(1));
      expect(signer.batches.single, hasLength(24));
      expect(signer.batches.single.every((p) => p.contains('/original_wound/')), isTrue);
      expect(checks, hasLength(24));
      expect(checks.first.imageUrl, endsWith('u1/original_wound/0.jpg?token=t'));
      expect(checks.first.overlayUrl, isNull);
      expect(checks.first.tissueUrl, isNull);
      expect(checks.first.maskUrl, isNull);
      expect(checks.first.originalImageName, '0.jpg', reason: 'cache keys use the stored name');
    });

    test('order kept; a missing photo is "" (as before); a bad row is skipped', () async {
      signer.missing = {'u1/original_wound/b.jpg'};
      final checks = await repo.checksFromRecords([
        _row('a.jpg'),
        {'image_url': 'broken'}, // no user_id
        _row('b.jpg'),
      ]);
      expect(checks.map((c) => c.originalImageName), ['a.jpg', 'b.jpg']);
      expect(checks[1].imageUrl, '');
    });

    test('over 100 files: batches of 100, all sent together', () async {
      final checks = await repo.checksFromRecords([for (var i = 0; i < 250; i++) _row('$i.jpg')]);
      expect(signer.batches.map((b) => b.length), [100, 100, 50]);
      expect(checks.where((c) => c.imageUrl.isNotEmpty), hasLength(250));
    });

    test('a failed batch gives empty photo links, not an error', () async {
      signer.fail = true;
      final checks = await repo.checksFromRecords([_row('a.jpg')]);
      expect(checks.single.imageUrl, '');
    });

    test('no rows: no request', () async {
      expect(await repo.checksFromRecords(const []), isEmpty);
      expect(signer.batches, isEmpty);
    });

    test('debug hook counts requests and files', () async {
      final seen = <(String, int)>[];
      SupabaseWoundsRepo.debugOnSign = (op, files) => seen.add((op, files));
      addTearDown(() => SupabaseWoundsRepo.debugOnSign = null);
      await repo.checksFromRecords([_row('a.jpg'), _row('b.jpg')]);
      expect(seen, [('getWounds', 2)]);
    });
  });

  group('signLayers', () {
    WoundImageModel check(String name) => WoundImageModel(
          userId: 'u1',
          imageUrl: 'https://x/$name-photo',
          originalImageName: name,
          boxes: const [],
          pixelsPerCm: 12.5,
        );

    test('two checks, three layers: one request of 6 files; photo and other fields untouched', () async {
      final signed = await repo.signLayers(
        [check('a'), check('b')],
        {WoundLayer.outline, WoundLayer.tissueMap, WoundLayer.mask},
      );
      expect(signer.batches.single, hasLength(6));
      expect(signed[0].overlayUrl, endsWith('u1/overlay_wound/a_overlay.webp?token=t'));
      expect(signed[1].tissueUrl, endsWith('u1/tissue_classification/b_tissue.webp?token=t'));
      expect(signed[1].maskUrl, endsWith('u1/segmentation_mask/b_mask.webp?token=t'));
      expect(signed[0].imageUrl, 'https://x/a-photo');
      expect(signed[0].pixelsPerCm, 12.5);
      expect(signed.map((c) => c.originalImageName), ['a', 'b']);
    });

    test('a missing file is null for that layer only, no error', () async {
      signer.missing = {'u1/overlay_wound/b_overlay.webp'};
      final signed = await repo.signLayers([check('a'), check('b')], {WoundLayer.outline});
      expect(signed[0].overlayUrl, isNotNull);
      expect(signed[1].overlayUrl, isNull);
    });

    test('layers not asked for keep their value', () async {
      final c = check('a')..tissueUrl = 'https://x/kept';
      final signed = await repo.signLayers([c], {WoundLayer.outline});
      expect(signed.single.tissueUrl, 'https://x/kept');
    });

    test('nothing to sign: no request', () async {
      expect(await repo.signLayers(const [], {WoundLayer.outline}), isEmpty);
      expect(await repo.signLayers([check('a')], const {}), hasLength(1));
      expect(signer.batches, isEmpty);
    });
  });
}
