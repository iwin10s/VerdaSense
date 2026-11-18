import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:wound_repository/wound_repository.dart';
// InferenceResult isn't exported by the package barrel; the repository
// interface isn't changed for a test.
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

/// Records the two repository calls a save makes; nothing touches the network.
class _RecordingRepository implements WoundRepository {
  final segmentationCalls = <List<BoundingBoxModel>>[];
  final saveCalls = <List<BoundingBoxModel>>[];

  @override
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  }) async {
    segmentationCalls.add(boxes);
    return InferenceResult(
      overlayBytes: Uint8List(0),
      maskBytes: Uint8List(0),
      tissueBytes: Uint8List(0),
      scores: const [0.9],
    );
  }

  @override
  Future<void> saveWoundWithResults({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    saveCalls.add(boxes);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 40 × 30 stored pixels, EXIF orientation 6: displays as 30 × 40
/// (test/fixtures/README.md).
final File _fixture = File('test/fixtures/exif_orientation_6.jpg');

void main() {
  // Image decoding (the same decodeImageFromList _onSaved uses) needs the
  // Flutter binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingRepository repo;
  late UploadBloc bloc;
  late List<UploadState> states;
  late StreamSubscription<UploadState> sub;

  // UI area 300 × 400, the same aspect as the 30 × 40 displayed image, so
  // the photo fills it (scale 10) and there's no letterbox band.
  setUp(() async {
    repo = _RecordingRepository();
    bloc = UploadBloc(woundRepository: repo);
    states = [];
    sub = bloc.stream.listen(states.add);
    bloc
      ..add(UploadImageCaptured(_fixture))
      ..add(const UploadUiImageSizeUpdated(300, 400));
    await _flush();
    states.clear();
  });

  tearDown(() async {
    await sub.cancel();
    await bloc.close();
  });

  Future<void> save(List<Rect> uiBoxes) async {
    final start = states.length;
    bloc.add(UploadSaved(uiBoxes));
    // Wait for this save's own final state (real file read + image decode).
    bool finished() =>
        states.length > start && states.sublist(start).any((s) => s.status != UploadStatus.saving);
    for (var i = 0; i < 40 && !finished(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  test('EXIF: the save path decodes the fixture as displayed (30 × 40), like FileImage',
      () async {
    // The size BoundingBox's Image.file gets.
    final info = await _resolve(FileImage(_fixture));
    expect((info.image.width, info.image.height), (30, 40));

    // The save path: a box over the whole UI area converts to the whole
    // photo only if _onSaved decoded the image as 30 × 40 (not 40 × 30).
    await save([const Rect.fromLTRB(0, 0, 300, 400)]);
    expect(states.last.status, UploadStatus.success);
    final box = repo.saveCalls.single.single;
    expect((box.x, box.y, box.width, box.height), (0.0, 0.0, 30.0, 40.0));
  });

  test('every box outside the photo: error, no repository calls', () async {
    await save([const Rect.fromLTRB(-90, -90, -10, -10)]);
    expect(states.map((s) => s.status), [UploadStatus.saving, UploadStatus.error]);
    expect(states.last.errorMessage, UploadBloc.noBoxOnPhotoMessage);
    expect(repo.segmentationCalls, isEmpty);
    expect(repo.saveCalls, isEmpty);
  });

  test('error → redraw a valid box → save reaches the repository', () async {
    await save([const Rect.fromLTRB(-90, -90, -10, -10)]);
    expect(states.last.status, UploadStatus.error);

    states.clear();
    await save([const Rect.fromLTRB(50, 50, 150, 150)]);
    expect(states.last.status, UploadStatus.success, reason: 'not stuck in error');
    expect(repo.segmentationCalls, hasLength(1));
    expect(repo.saveCalls, hasLength(1));
  });

  test('the same bad save twice shows the error twice (saving in between)', () async {
    await save([const Rect.fromLTRB(-90, -90, -10, -10)]);
    await save([const Rect.fromLTRB(-90, -90, -10, -10)]);
    expect(states.map((s) => s.status),
        [UploadStatus.saving, UploadStatus.error, UploadStatus.saving, UploadStatus.error]);
  });

  test('control: one valid box saves directly', () async {
    await save([const Rect.fromLTRB(100, 100, 200, 300)]);
    expect(states.last.status, UploadStatus.success);
    final box = repo.saveCalls.single.single;
    expect((box.x, box.y, box.width, box.height), (10.0, 10.0, 10.0, 20.0));
  });

  test('double submit: a second save while the first runs is ignored (decision AU)', () async {
    final start = states.length;
    bloc
      ..add(const UploadSaved([Rect.fromLTRB(100, 100, 200, 300)]))
      ..add(const UploadSaved([Rect.fromLTRB(100, 100, 200, 300)]));
    for (var i = 0; i < 40 && !states.sublist(start).any((s) => s.status == UploadStatus.success); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(repo.segmentationCalls, hasLength(1), reason: 'the Space is called once');
    expect(repo.saveCalls, hasLength(1));
    final run = states.sublist(start).map((s) => s.status).toList();
    expect(run.where((s) => s == UploadStatus.success), hasLength(1));
    expect(run, isNot(contains(UploadStatus.error)));
  });

  test('a mix: only the boxes on the photo reach the repository, clamped', () async {
    await save(const [
      Rect.fromLTRB(-90, -90, -10, -10), // outside → dropped
      Rect.fromLTRB(250, 350, 400, 500), // partly outside → clamped
      Rect.fromLTRB(0, 0, 100, 100), // inside
    ]);
    expect(states.last.status, UploadStatus.success);
    final boxes = repo.saveCalls.single
        .map((b) => (b.x, b.y, b.width, b.height))
        .toList();
    expect(boxes, [(25.0, 35.0, 5.0, 5.0), (0.0, 0.0, 10.0, 10.0)]);
    expect(repo.segmentationCalls.single, hasLength(2), reason: 'the server gets the same boxes');
  });
}

Future<void> _flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<ImageInfo> _resolve(ImageProvider provider) {
  final completer = Completer<ImageInfo>();
  final stream = provider.resolve(ImageConfiguration.empty);
  late ImageStreamListener listener;
  listener = ImageStreamListener((info, _) {
    completer.complete(info);
    stream.removeListener(listener);
  }, onError: (e, st) => completer.completeError(e, st));
  stream.addListener(listener);
  return completer.future;

}
