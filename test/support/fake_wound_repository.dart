import 'dart:async';

import 'package:wound_repository/wound_repository.dart';

/// WoundRepository fake: [emit] pushes a list to every getWounds() stream.
/// Methods a test doesn't use throw NoSuchMethodError.
class FakeWoundRepository implements WoundRepository {
  final _wounds = StreamController<List<WoundImageModel>>.broadcast();
  List<WoundImageModel>? _last;

  void emit(List<WoundImageModel> wounds) {
    _last = wounds;
    _wounds.add(wounds);
  }

  @override
  Stream<List<WoundImageModel>> getWounds() async* {
    if (_last != null) yield _last!;
    yield* _wounds.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A check with one 10×10 box, newest-first friendly.
WoundImageModel fakeCheck(
  String name, {
  String? site,
  DateTime? at,
  double? ppc,
  String? overlayUrl,
}) =>
    WoundImageModel(
      userId: 'u',
      imageUrl: 'https://x/$name',
      overlayUrl: overlayUrl,
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: 10, height: 10)],
      createdAt: at,
      woundType: site,
      pixelsPerCm: ppc,
    );
