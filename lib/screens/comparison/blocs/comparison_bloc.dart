import 'dart:async';
import 'dart:developer';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:wound_repository/wound_repository.dart';

import 'comparison_event.dart';
import 'comparison_state.dart';

class ComparisonBloc extends Bloc<ComparisonEvent, ComparisonState> {
  final WoundRepository _woundRepository;
  StreamSubscription<List<WoundComparisonModel>>? _comparisonSubscription;

  /// Site the picker and history are limited to; null = every site.
  String? _site;

  /// Image names of the site's checks, used to match saved comparisons
  /// (WoundComparisonModel has no woundType).
  Set<String> _siteImageNames = const {};
  List<WoundComparisonModel> _allComparisons = const [];

  ComparisonBloc({required WoundRepository woundRepository})
      : _woundRepository = woundRepository,
        super(const ComparisonState()) {
    on<ComparisonStarted>(_onStarted);
    on<ComparisonWoundASelected>(_onWoundASelected);
    on<ComparisonWoundBSelected>(_onWoundBSelected);
    on<ComparisonWoundADeselected>(_onWoundADeselected);
    on<ComparisonWoundBDeselected>(_onWoundBDeselected);
    on<ComparisonCompareRequested>(_onCompareRequested);
    on<ComparisonLoadFromHistory>(_onLoadFromHistory);
    on<ComparisonWoundsRefreshed>(_onWoundsRefreshed);
    on<_ComparisonsUpdated>(_onComparisonsUpdated);
    on<_ComparisonsFailed>(_onComparisonsFailed);
  }

  bool _inSite(WoundImageModel wound) => _site == null || woundSiteOf(wound) == _site;

  /// The saved comparisons that belong to the selected site.
  List<WoundComparisonModel> _siteComparisons() => _site == null
      ? _allComparisons
      : [
          for (final c in _allComparisons)
            if (_siteImageNames.contains(c.woundAImageName) ||
                _siteImageNames.contains(c.woundBImageName))
              c,
        ];

  /// Saved comparisons received from the repository at least once.
  bool _comparisonsReceived = false;

  /// The site's checks are known (needed to match comparisons to a site).
  bool _siteChecksKnown = false;

  /// "Loaded" only when the site filter can be applied: comparisons have
  /// arrived and, for a site, its checks too. Before that the list would be
  /// filtered against no checks and wrongly read "No comparisons yet".
  bool get _comparisonsReady => _comparisonsReceived && (_site == null || _siteChecksKnown);

  void _watchComparisons() {
    _comparisonSubscription?.cancel();
    _comparisonSubscription = _woundRepository.getComparisons().listen(
      (comparisons) => add(_ComparisonsUpdated(comparisons)),
      onError: (Object e) => add(_ComparisonsFailed(e.toString())),
    );
  }

  void _onComparisonsUpdated(_ComparisonsUpdated event, Emitter<ComparisonState> emit) {
    _allComparisons = event.comparisons;
    _comparisonsReceived = true;
    emit(state.copyWith(comparisons: _siteComparisons(), comparisonsLoaded: _comparisonsReady));
  }

  void _onComparisonsFailed(_ComparisonsFailed event, Emitter<ComparisonState> emit) {
    emit(state.copyWith(comparisonsLoaded: true, comparisonsError: event.message));
  }

  // Fetch the available wounds
  Future<void> _onStarted(
    ComparisonStarted event,
    Emitter<ComparisonState> emit,
  ) async {
    _site = event.woundType;
    emit(state.copyWith(status: ComparisonStatus.loading));
    _watchComparisons();

    // emit.forEach (not a plain `await for`), so close() cancels the
    // subscription: a ComparisonBloc made per wound detail screen must stop
    // listening when the screen closes.
    await emit.forEach<List<WoundImageModel>>(
      _woundRepository.getWounds().asyncMap(_availableForSite),
      onData: (availableWounds) => state.copyWith(
        status: ComparisonStatus.success,
        availableWounds: availableWounds,
        comparisons: _siteComparisons(),
        comparisonsLoaded: _comparisonsReady,
      ),
      // Without the site's checks, comparisons can't be matched to the
      // site: show their error state rather than loading forever.
      onError: (e, _) => state.copyWith(
        status: ComparisonStatus.failure,
        errorMessage: e.toString(),
        comparisonsLoaded: _site == null ? null : true,
        comparisonsError: _site == null ? null : e.toString(),
      ),
    );
  }

  /// The selected site's checks that have an overlay (the picker only
  /// offers those). Also records the site's image names for the history.
  Future<List<WoundImageModel>> _availableForSite(List<WoundImageModel> wounds) async {
    final siteWounds = wounds.where(_inSite).toList();
    _siteImageNames = {for (final w in siteWounds) w.originalImageName};
    _siteChecksKnown = true;
    // One overlay lookup per check, all at once (same result and order as
    // the old one-by-one loop; a failed lookup still just drops that check).
    final hasOverlay = await Future.wait(siteWounds.map((wound) async {
      try {
        return await _woundRepository.getOverlayUrl(wound.originalImageName) != null;
      } catch (_) {
        return false;
      }
    }));
    return [
      for (var i = 0; i < siteWounds.length; i++)
        if (hasOverlay[i]) siteWounds[i],
    ];
  }

  // Set user selection for wound A (for compare progress screen)
  void _onWoundASelected(
    ComparisonWoundASelected event,
    Emitter<ComparisonState> emit,
  ) {
    emit(state.copyWith(woundA: event.wound));
  }

  // Set user selection for wound B (for compare progress screen)
  void _onWoundBSelected(
    ComparisonWoundBSelected event,
    Emitter<ComparisonState> emit,
  ) {
    emit(state.copyWith(woundB: event.wound));
  }

  // Remove user selection for wound A
  void _onWoundADeselected(
    ComparisonWoundADeselected event,
    Emitter<ComparisonState> emit,
  ) {
    // Manually construct the state to force woundA to be null
    emit(ComparisonState(
      status: state.status,
      // Force woundA to null
      woundA: null, 
      // Keep everything else from current state
      woundB: state.woundB,
      previousWound: state.previousWound,
      currentWound: state.currentWound,
      previousWoundOverlayUrl: state.previousWoundOverlayUrl,
      currentWoundOverlayUrl: state.currentWoundOverlayUrl,
      previousWoundMaskUrl: state.previousWoundMaskUrl,
      currentWoundMaskUrl: state.currentWoundMaskUrl,
      previousWoundTissueUrl: state.previousWoundTissueUrl,
      currentWoundTissueUrl: state.currentWoundTissueUrl,
      woundSizeChange: state.woundSizeChange,
      errorMessage: state.errorMessage,
      availableWounds: state.availableWounds,
      comparisonDate: state.comparisonDate,
      // Keep the saved comparisons (they were dropped here before).
      comparisons: state.comparisons,
      comparisonsLoaded: state.comparisonsLoaded,
      comparisonsError: state.comparisonsError,
    ));
  }

  // Remove user selection for wound B
  void _onWoundBDeselected(
    ComparisonWoundBDeselected event,
    Emitter<ComparisonState> emit,
  ) {
    emit(ComparisonState(
      status: state.status,
      woundA: state.woundA,
      // Force woundB to null
      woundB: null, 
      // Keep everything else from current state
      previousWound: state.previousWound,
      currentWound: state.currentWound,
      previousWoundOverlayUrl: state.previousWoundOverlayUrl,
      currentWoundOverlayUrl: state.currentWoundOverlayUrl,
      previousWoundMaskUrl: state.previousWoundMaskUrl,
      currentWoundMaskUrl: state.currentWoundMaskUrl,
      previousWoundTissueUrl: state.previousWoundTissueUrl,
      currentWoundTissueUrl: state.currentWoundTissueUrl,
      woundSizeChange: state.woundSizeChange,
      errorMessage: state.errorMessage,
      availableWounds: state.availableWounds,
      comparisonDate: state.comparisonDate,
      // Keep the saved comparisons (they were dropped here before).
      comparisons: state.comparisons,
      comparisonsLoaded: state.comparisonsLoaded,
      comparisonsError: state.comparisonsError,
    ));
  }

  // --------------------------------------------------------------------------
  // OPTIMIZED COMPARE LOGIC
  // --------------------------------------------------------------------------
  Future<void> _onCompareRequested(
    ComparisonCompareRequested event,
    Emitter<ComparisonState> emit,
  ) async {
    if (state.woundA == null || state.woundB == null) {
      emit(state.copyWith(errorMessage: 'Please select both wounds to compare'));
      return;
    }

    emit(state.copyWith(status: ComparisonStatus.loading));

    try {
      final selectionA = state.woundA!;
      final selectionB = state.woundB!;

      // 1. Identify Chronological Order (Oldest = A, Newest = B)
      final bool isAOlder = selectionA.createdAt != null && 
                            selectionB.createdAt != null &&
                            selectionA.createdAt!.isBefore(selectionB.createdAt!);

      final WoundImageModel baselineWound = isAOlder ? selectionA : selectionB;
      final WoundImageModel targetWound = isAOlder ? selectionB : selectionA;

      // The model already contains pre-fetched signed URLs for overlay, mask, and tissue.


      final baselineOverlayUrl = baselineWound.overlayUrl;
      final targetOverlayUrl = targetWound.overlayUrl;
      final baselineMask = baselineWound.maskUrl;
      final targetMask = targetWound.maskUrl;
      final baselineTissueUrl = baselineWound.tissueUrl;
      final targetTissueUrl = targetWound.tissueUrl;

      if (baselineMask == null || targetMask == null) {
        throw Exception('Missing segmentation masks for comparison');
      }

      // 3. Process Comparison 
      // baselineMask (Old) becomes 'pixelsA', targetMask (New) becomes 'pixelsB'
      // This makes the sizeChange = ((New - Old) / Old) * 100
      final processingResult = await _processComparison(baselineMask, targetMask);

      // 4. Save to Backend
      final savedComparison = await _woundRepository.saveComparison(
        previousImageName: baselineWound.originalImageName,
        currentImageName: targetWound.originalImageName,
        previousDate: baselineWound.createdAt,
        currentDate: targetWound.createdAt,
        sizeChangePct: processingResult.sizeChange,
        overlayBytes: processingResult.pngBytes,
      );

      // 5. Emit Success with fresh URLs aligned to chronological order
      emit(state.copyWith(
        status: ComparisonStatus.success,
        // Keep user selections for the "Back" screen
        woundA: selectionA,
        woundB: selectionB,
        
        // Set chronological comparison results
        previousWound: baselineWound,
        currentWound: targetWound,
        previousWoundOverlayUrl: baselineOverlayUrl,
        currentWoundOverlayUrl: targetOverlayUrl,
        previousWoundMaskUrl: baselineMask,
        currentWoundMaskUrl: targetMask,
        previousWoundTissueUrl: baselineTissueUrl,
        currentWoundTissueUrl: targetTissueUrl,
        
        woundSizeChange: processingResult.sizeChange,
        comparisonDate: savedComparison.createdAt,
      ));
    } catch (e) {
      log("Comparison Error: $e");
      emit(state.copyWith(status: ComparisonStatus.failure, errorMessage: e.toString()));
    }
  }

  // The "All-in-One" Optimized Function
  Future<ComparisonProcessingResult> _processComparison(String urlA, String urlB) async {
    final responses = await Future.wait([
      http.get(Uri.parse(urlA)),
      http.get(Uri.parse(urlB)),
    ]);

    if (responses[0].statusCode != 200 || responses[1].statusCode != 200) {
      throw Exception('Failed to download mask images');
    }

    const int kSize = 1024;

    // Decode full masks
    final codecA = await ui.instantiateImageCodec(responses[0].bodyBytes);
    final codecB = await ui.instantiateImageCodec(responses[1].bodyBytes);

    final frameA = await codecA.getNextFrame();
    final frameB = await codecB.getNextFrame();
    
    // --- NEW: Align both wounds to the center of the 1024x1024 canvas ---
    final imageA = await _alignAndCenterWound(frameA.image, kSize);
    final imageB = await _alignAndCenterWound(frameB.image, kSize);

    final bytesA = await imageA.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytesB = await imageB.toByteData(format: ui.ImageByteFormat.rawRgba);

    if (bytesA == null || bytesB == null) throw Exception("Failed to decode image bytes");

    final isolateResult = await compute(
      processComparisonTask,
      OverlayTaskData(bytesA, bytesB, kSize, kSize),
    );

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      isolateResult.rawOverlayBytes,
      kSize,
      kSize,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final finalImage = await completer.future;
    final pngByteData = await finalImage.toByteData(format: ui.ImageByteFormat.png);
    final pngBytes = pngByteData!.buffer.asUint8List();

    return ComparisonProcessingResult(isolateResult.sizeChange, pngBytes);
  }

  // --- NEW HELPER 1: Find the Bounding Box of the white pixels ---
  ui.Rect _getWoundBounds(Uint8List pixels, int width, int height) {
    int minX = width, maxX = 0, minY = height, maxY = 0;
    bool found = false;

    for (int i = 0; i < pixels.length; i += 4) {
      // Check if pixel is "White" (Wound)
      if (pixels[i] > 200) { 
        int pixelIndex = i ~/ 4;
        int x = pixelIndex % width;
        int y = pixelIndex ~/ width;

        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        found = true;
      }
    }
    
    if (!found) return ui.Rect.zero;
    
    // Return the rectangle encompassing the wound
    return ui.Rect.fromLTRB(
      minX.toDouble(), 
      minY.toDouble(), 
      maxX.toDouble(), 
      maxY.toDouble()
    );
  }

  // --- NEW HELPER 2: Crop the wound and center it on a fixed square canvas ---
  Future<ui.Image> _alignAndCenterWound(ui.Image mask, int canvasSize) async {
    final byteData = await mask.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) return mask;

    final bounds = _getWoundBounds(
      byteData.buffer.asUint8List(), 
      mask.width, 
      mask.height
    );

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    
    // Draw black background
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, canvasSize.toDouble(), canvasSize.toDouble()), 
      ui.Paint()..color = const ui.Color(0xFF000000)
    );

    if (bounds != ui.Rect.zero) {
      // Calculate coordinates to place the wound in the center of the canvas
      double dx = (canvasSize - bounds.width) / 2;
      double dy = (canvasSize - bounds.height) / 2;

      canvas.drawImageRect(
        mask,
        bounds, // Source rectangle (just the wound)
        ui.Rect.fromLTWH(dx, dy, bounds.width, bounds.height), // Destination (centered)
        ui.Paint(),
      );
    }

    return await recorder.endRecording().toImage(canvasSize, canvasSize);
  }
  
  Future<void> _onLoadFromHistory(
    ComparisonLoadFromHistory event,
    Emitter<ComparisonState> emit,
  ) async {
    emit(state.copyWith(status: ComparisonStatus.loading));
    try {
      final comparison = event.comparison;
      final wounds = await _woundRepository.getWoundsByImageNames([
        comparison.woundAImageName,
        comparison.woundBImageName,
      ]);

      // 1. Identify which is which based on the saved comparison record
      // The saved comparison uses previousImageName (woundAImageName) and currentImageName (woundBImageName)
      final previousWound = wounds.firstWhere((w) => w.originalImageName == comparison.woundAImageName);
      final currentWound = wounds.firstWhere((w) => w.originalImageName == comparison.woundBImageName);

      // The model already contains pre-fetched signed URLs for all image layers.


      emit(state.copyWith(
        status: ComparisonStatus.success,
        // Set user selections (for navigation back to compare progress screen)
        woundA: previousWound,
        woundB: currentWound,
        // Set chronological comparison results
        previousWound: previousWound,
        currentWound: currentWound,
        previousWoundOverlayUrl: previousWound.overlayUrl,
        currentWoundOverlayUrl: currentWound.overlayUrl,
        previousWoundMaskUrl: previousWound.maskUrl,
        currentWoundMaskUrl: currentWound.maskUrl,
        previousWoundTissueUrl: previousWound.tissueUrl,
        currentWoundTissueUrl: currentWound.tissueUrl,
        woundSizeChange: comparison.sizeChangePct,
        comparisonDate: comparison.createdAt,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: ComparisonStatus.failure,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _onWoundsRefreshed(ComparisonEvent event, Emitter<ComparisonState> emit) async {
    try {
      final wounds = await _woundRepository.getWounds().first.timeout(
        const Duration(seconds: 5),
        onTimeout: () => [],
      );
      final List<WoundImageModel> availableWounds = [];
      for (final wound in wounds.where(_inSite)) {
        try {
          final overlayUrl = await _woundRepository.getOverlayUrl(wound.originalImageName);
          if (overlayUrl != null) availableWounds.add(wound);
        } catch (_) {}
      }
      emit(state.copyWith(
          status: ComparisonStatus.success,
          availableWounds: availableWounds,
      ));
    } catch (e) {
      log("Failed to refresh: $e");
    }
  }

  @override
  Future<void> close() {
    _comparisonSubscription?.cancel();
    return super.close();
  }
}


class _ComparisonsUpdated extends ComparisonEvent {
  const _ComparisonsUpdated(this.comparisons);
  final List<WoundComparisonModel> comparisons;

  @override
  List<Object?> get props => [comparisons];
}

class _ComparisonsFailed extends ComparisonEvent {
  const _ComparisonsFailed(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

// --------------------------------------------------------------------------
// ISOLATE DATA STRUCTURES & TASKS
// --------------------------------------------------------------------------

class ComparisonProcessingResult {
  final double sizeChange;
  final Uint8List pngBytes;
  ComparisonProcessingResult(this.sizeChange, this.pngBytes);
}

class IsolateResult {
  final double sizeChange;
  final Uint8List rawOverlayBytes;
  IsolateResult(this.sizeChange, this.rawOverlayBytes);
}

class OverlayTaskData {
  final ByteData bytesA;
  final ByteData bytesB;
  final int width;
  final int height;
  OverlayTaskData(this.bytesA, this.bytesB, this.width, this.height);
}

// Combined Task: Counts pixels AND generates overlay raw bytes
Future<IsolateResult> processComparisonTask(OverlayTaskData data) async {
  final pixelsA = data.bytesA.buffer.asUint8List();
  final pixelsB = data.bytesB.buffer.asUint8List();
  final width = data.width;
  final height = data.height;
  final length = pixelsA.length;
  
  final output = Uint8List(length);
  
  int countA = 0;
  int countB = 0;

  for (int i = 0; i < length; i += 4) {
    // Current Pixel position
    int pixelIndex = i ~/ 4;
    int x = pixelIndex % width;
    int y = pixelIndex ~/ width;

    bool isWhiteA = pixelsA[i] > 200; 
    bool isWhiteB = pixelsB[i] > 200;

    if (isWhiteA) countA++;
    if (isWhiteB) countB++;

    // --- BORDER DETECTION LOGIC ---
    bool isBorderA = false;
    bool isBorderB = false;

    // Only check for borders if the pixel is actually a wound pixel
    if (isWhiteA || isWhiteB) {
      // Check 4-connectivity (Up, Down, Left, Right)
      // We check if we are within bounds and if the neighbor is background
      if (x > 0 && x < width - 1 && y > 0 && y < height - 1) {
        if (isWhiteA) {
          // Check if any neighbor in Mask A is background
          if (pixelsA[i - 4] <= 200 ||          // Left
              pixelsA[i + 4] <= 200 ||          // Right
              pixelsA[i - (width * 4)] <= 200 || // Up
              pixelsA[i + (width * 4)] <= 200) { // Down
            isBorderA = true;
          }
        }
        if (isWhiteB) {
          if (pixelsB[i - 4] <= 200 || 
              pixelsB[i + 4] <= 200 || 
              pixelsB[i - (width * 4)] <= 200 || 
              pixelsB[i + (width * 4)] <= 200) {
            isBorderB = true;
          }
        }
      }
    }

    // --- COLORING LOGIC (decision AO, C3) ---
    // Two neutral colours, no green / red verdict:
    //   earlier only = primary (plain fill), later only = slate (dotted),
    //   both = striped mix.
    // Each region's edge is drawn solid in its colour. Primary and slate are
    // only ~1.1:1 apart in contrast, so the three fills also differ by
    // pattern (plain / dots / stripes) and are never told apart by colour
    // alone.
    if (isWhiteA && !isWhiteB) {
      _assignRgba(output, i, _earlier, isBorderA ? 255 : 70);
    } else if (isWhiteB && !isWhiteA) {
      final dot = x % 6 < 2 && y % 6 < 2;
      _assignRgba(output, i, _later, isBorderB ? 255 : (dot ? 230 : 45));
    } else if (isWhiteA && isWhiteB) {
      if (isBorderA) {
        _assignRgba(output, i, _earlier, 255);
      } else if (isBorderB) {
        _assignRgba(output, i, _later, 255);
      } else {
        final stripe = (x + y) % 10 < 3;
        _assignRgba(output, i, _both, stripe ? 220 : 90);
      }
    } else {
      // Background
      _assignColor(output, i, 0, 0, 0, 0);
    }
  }

  // 5. Finalize Calculation
  double sizeChange = 0.0;
  if (countA == 0) {
    sizeChange = countB > 0 ? 100.0 : 0.0;
  } else {
    sizeChange = ((countB - countA) / countA) * 100;
  }

  return IsolateResult(sizeChange, output); 
}

// Helper to keep the loop clean
/// The overlay's RGB colours, from the theme tokens.
final List<int> _earlier = _rgb(AppColors.compareEarlier);
final List<int> _later = _rgb(AppColors.compareLater);
final List<int> _both = _rgb(AppColors.compareBoth);

List<int> _rgb(ui.Color c) => [(c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round()];

void _assignRgba(Uint8List list, int i, List<int> rgb, int a) =>
    _assignColor(list, i, rgb[0], rgb[1], rgb[2], a);

void _assignColor(Uint8List list, int i, int r, int g, int b, int a) {
  list[i] = r;
  list[i + 1] = g;
  list[i + 2] = b;
  list[i + 3] = a;
}