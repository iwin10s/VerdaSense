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

  /// Fails the wounds stream (Home's error state).
  void fail(Object error) => _wounds.addError(error);

  @override
  Future<List<WoundImageModel>> getWoundsByImageNames(List<String> imageNames) async =>
      [for (final w in _last ?? const <WoundImageModel>[]) if (imageNames.contains(w.originalImageName)) w];

  /// How many times getWounds() was called (re-subscriptions).
  int getWoundsCalls = 0;

  /// How many times getTissueUrl() was called (Wounds no longer calls it).
  int getTissueUrlCalls = 0;

  @override
  Future<String?> getTissueUrl(String imageName) async {
    getTissueUrlCalls++;
    return null;
  }

  @override
  Stream<List<WoundImageModel>> getWounds() {
    // A plain controller rather than async*: cancelling an async* stream
    // parked in `yield*` doesn't complete under the widget-test clock, which
    // made Bloc.close (and sign-out's clear) wait forever.
    late final StreamController<List<WoundImageModel>> out;
    StreamSubscription<List<WoundImageModel>>? source;
    out = StreamController<List<WoundImageModel>>(
      onListen: () {
        getWoundsCalls++;
        if (_last != null) out.add(_last!);
        source = _wounds.stream.listen(out.add, onError: out.addError, onDone: out.close);
      },
      onCancel: () => source?.cancel(),
    );
    return out.stream;
  }

  final _comparisons = StreamController<List<WoundComparisonModel>>.broadcast();
  List<WoundComparisonModel>? _lastComparisons;

  void emitComparisons(List<WoundComparisonModel> comparisons) {
    _lastComparisons = comparisons;
    _comparisons.add(comparisons);
  }

  @override
  Stream<List<WoundComparisonModel>> getComparisons() async* {
    if (_lastComparisons != null) yield _lastComparisons!;
    yield* _comparisons.stream;
  }

  /// Image names that have an overlay (everything, by default).
  Set<String>? withOverlay;

  @override
  Future<String?> getOverlayUrl(String imageName) async =>
      (withOverlay == null || withOverlay!.contains(imageName)) ? 'overlay:$imageName' : null;

  /// signLayers calls: the image names and layers of each batch.
  final List<({List<String> names, Set<WoundLayer> layers})> signLayersCalls = [];

  /// Makes signLayers throw (a failed batch request).
  Object? signLayersError;

  /// Keeps signLayers pending until [close] (the frame stays in its loading
  /// look). For tests that run real async time with a check on screen: the
  /// image cache plugin isn't available in tests.
  bool holdSignLayers = false;
  final _released = Completer<void>();

  /// Like the real batch: one call for all [checks]. A layer the check
  /// already carries keeps that link (test data); otherwise the outline
  /// follows [withOverlay] and the other layers are 'layer:name'.
  @override
  Future<List<WoundImageModel>> signLayers(List<WoundImageModel> checks, Set<WoundLayer> layers) async {
    signLayersCalls.add((names: [for (final c in checks) c.originalImageName], layers: layers));
    if (holdSignLayers) await _released.future;
    final error = signLayersError;
    if (error != null) throw error;
    return [
      for (final c in checks)
        WoundImageModel(
          id: c.id,
          userId: c.userId,
          imageUrl: c.imageUrl,
          overlayUrl: !layers.contains(WoundLayer.outline)
              ? c.overlayUrl
              : (c.overlayUrl ?? await getOverlayUrl(c.originalImageName)),
          tissueUrl: !layers.contains(WoundLayer.tissueMap) ? c.tissueUrl : c.tissueUrl,
          maskUrl: !layers.contains(WoundLayer.mask) ? c.maskUrl : (c.maskUrl ?? 'mask:${c.originalImageName}'),
          originalImageName: c.originalImageName,
          boxes: c.boxes,
          createdAt: c.createdAt,
          woundType: c.woundType,
          pixelsPerCm: c.pixelsPerCm,
          tissueComposition: c.tissueComposition,
        ),
    ];
  }

  /// Ends every stream. ComparisonBloc listens with a plain `await for`,
  /// and Bloc.close waits for running handlers, so close this first.
  Future<void> close() async {
    if (!_released.isCompleted) _released.complete();
    await _wounds.close();
    await _comparisons.close();
  }

  List<String> categories = const ['Leg'];

  @override
  Future<List<String>> getWoundCategories() async => categories;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WoundComparisonModel fakeComparison(String id, String a, String b) => WoundComparisonModel(
      id: id,
      userId: 'u',
      woundAImageName: a,
      woundBImageName: b,
      previousDate: null,
      currentDate: null,
      sizeChangePct: -10,
      overlayPath: null,
      createdAt: null,
    );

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
