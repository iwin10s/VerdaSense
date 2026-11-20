import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:ui' show Rect, Size;

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/cupertino.dart';
import 'package:wound_repository/wound_repository.dart';
import 'package:verdasense/measurement/measurement.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/upload/scale_check.dart';
// InferenceResult isn't exported by the package barrel; the repository
// interface isn't changed (it already returns this type).
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

part 'upload_event.dart';
part 'upload_state.dart';

/// Bloc driving the Upload module flow from selecting source to bounding box.
class UploadBloc extends Bloc<UploadEvent, UploadState> {

  final WoundRepository woundRepository;

  /// Shown when every drawn box lies outside the photo (decision AK).
  static const String noBoxOnPhotoMessage = 'Draw the box over the wound in the photo';

  /// The most recent existing check of a wound site, for the scale check
  /// (decision AU). Null (or returning null) = no check.
  final ScaleSample? Function(String site)? previousCheckOf;

  /// The unified CV API (verdasense.cv.v1). When set, Mark asks YOLO for a
  /// suggested box first and Analyse uses /v1/cv/analyze, then the T.I.M.E.
  /// review; when null, the legacy Space flow runs unchanged.
  final CvAnalysisClient? cvClient;

  bool get usesUnifiedCv => cvClient != null;

  UploadBloc({required this.woundRepository, this.previousCheckOf, this.cvClient})
      : super(const UploadState.initial()) {
    on<UploadSourceSelected>(_onSourceSelected);
    on<UploadImageCaptured>(_onImageCaptured);
    on<UploadBoundingBoxRemoved>(_onBoundingBoxRemoved);
    on<UploadBoundingBoxesConfirmed>(_onBoundingBoxesConfirmed);
    on<UploadSaved>(_onSaved);
    on<UploadReset>(_onReset);
    on<UploadUiImageSizeUpdated>(_onUploadUiImageSizeUpdated);
    on<UploadReferenceScaleSet>(_onUploadReferenceScaleSet);
    on<UploadWoundTypeSet>(_onWoundTypeSet);
    on<UploadCategoriesFetchRequested>(_onCategoriesFetchRequested);
    on<UploadCategoryAdded>(_onCategoryAdded);
    on<UploadRetryRequested>(_onRetry);
    on<UploadScaleWarningAccepted>(_onScaleWarningAccepted);
    on<UploadScaleRedrawRequested>(_onScaleRedrawRequested);
    on<UploadScaleRedrawConfirmed>(_onScaleRedrawConfirmed);
    on<UploadRetakeRequested>(_onRetake);
    on<UploadDetectRequested>(_onDetectRequested);
    on<UploadAssessmentConfirmed>(_onAssessmentConfirmed);
  }

  Future<void> _onCategoriesFetchRequested(UploadCategoriesFetchRequested event, Emitter<UploadState> emit) async {
    try {
      final categories = await woundRepository.getWoundCategories();
      emit(state.copyWith(categories: categories));
      if (categories.isNotEmpty && state.woundType == null) {
        emit(state.copyWith(woundType: categories.first));
      }
    } catch (e) {
      log('Error fetching categories: $e');
    }
  }

  void _onCategoryAdded(UploadCategoryAdded event, Emitter<UploadState> emit) {
    final List<String> newCategories = List.from(state.categories);
    if (!newCategories.contains(event.category)) {
      newCategories.add(event.category);
      newCategories.sort();
      emit(state.copyWith(categories: newCategories, woundType: event.category));
    } else {
      emit(state.copyWith(woundType: event.category));
    }
  }

  void _onWoundTypeSet(UploadWoundTypeSet event, Emitter<UploadState> emit) {
    emit(state.copyWith(woundType: event.woundType));
  }

  void _onUploadReferenceScaleSet(UploadReferenceScaleSet event, Emitter<UploadState> emit) {
    emit(state.copyWith(pixelsPerCm: event.pixelsPerCm));
  }

  // When user picks camera/gallery, the state updates its source
  void _onSourceSelected(UploadSourceSelected event, Emitter<UploadState> emit) {
    emit(state.copyWith(source: event.source));
  }

  // After user captures/selects an image, save it into state
  void _onImageCaptured(UploadImageCaptured event, Emitter<UploadState> emit) {
    // A new photo: nothing detected or analysed for it yet.
    emit(state.copyWith(
      imageFile: event.imageFile,
      detectStatus: CvDetectStatus.idle,
      detectFailure: () => null,
      detection: () => null,
      detectedImagePath: () => null,
      suggestedBox: () => null,
      decodedImageSize: () => null,
      cvResult: () => null,
      assessment: () => null,
      savedWoundId: () => null,
      savedAssessment: () => null,
    ));
  }

  // Removes a bounding box at a given index (if valid)
  void _onBoundingBoxRemoved(UploadBoundingBoxRemoved event, Emitter<UploadState> emit) {
    final newBoxes = List<Rect>.from(state.boundingBoxes);
    if (event.index >= 0 && event.index < newBoxes.length) {
      newBoxes.removeAt(event.index);
      emit(state.copyWith(boundingBoxes: newBoxes));
    }
  }

  // 
  void _onBoundingBoxesConfirmed(UploadBoundingBoxesConfirmed event, Emitter<UploadState> emit) {
    // Keep the current state, just confirm the boxes are ready
    emit(state);
  }

  void _onUploadUiImageSizeUpdated(UploadUiImageSizeUpdated event, Emitter<UploadState> emit) {
    emit(state.copyWith(
      uiImageWidth: event.width,
      uiImageHeight: event.height,
    ));
  }

  // Converts UI bounding boxes drawn on a scaled image back to the original
  // image's pixel coordinates. Delegates to lib/measurement (Batch T-a).
  List<Rect> convertUiBoxesToOriginal({
    required List<Rect> uiBoxes,
    required double uiWidth,
    required double uiHeight,
    required double imageWidth,
    required double imageHeight,
  }) {
    return uiBoxesToImage(
      uiSize: Size(uiWidth, uiHeight),
      imageSize: Size(imageWidth, imageHeight),
      boxes: uiBoxes,
    );
  }

  Future<void> _onSaved(UploadSaved event, Emitter<UploadState> emit) async {
    // One analysis at a time: a repeat tap while saving does nothing
    // (decision AU).
    if (_busy) return;
    if (state.imageFile == null) {
      _fail(emit, UploadFailure.unexpected, 'No image selected');
      return;
    }
    
    if (event.boxes.isEmpty) {
      _fail(emit, UploadFailure.boxOutsidePhoto, 'Please draw a bounding box around the wound');
      return;
    }

    if (state.uiImageWidth == null || state.uiImageHeight == null) {
      _fail(emit, UploadFailure.unexpected, 'UI error: Image dimensions not captured.');
      return;
    }

    // A new analysis: nothing held from an earlier one.
    emit(state.copyWith(
      status: UploadStatus.saving,
      phase: () => UploadPhase.analysing,
      failure: () => null,
      pendingBoxes: () => null,
      pendingImageName: () => null,
      pendingInference: () => null,
    ));

    try {
      final imageBytes = await state.imageFile!.readAsBytes();
      final decodedImage = await decodeImageFromList(imageBytes);
      final originalWidth = decodedImage.width.toDouble();
      final originalHeight = decodedImage.height.toDouble();
      
      final convertedBoxes = convertUiBoxesToOriginal(
        uiBoxes: event.boxes,
        uiWidth: state.uiImageWidth!,
        uiHeight: state.uiImageHeight!,
        imageWidth: originalWidth,
        imageHeight: originalHeight,
      );

      // Keep only what lies on the photo (Batch T-b, decision AK). This runs
      // after the `saving` state, so a repeated bad save is a new state and
      // the error dialog shows every time.
      final insidePhoto =
          clampBoxesToImage(convertedBoxes, Size(originalWidth, originalHeight));
      if (insidePhoto.isEmpty) {
        _fail(emit, UploadFailure.boxOutsidePhoto, noBoxOnPhotoMessage);
        return;
      }

      var boxes = insidePhoto
          .map((rect) => BoundingBoxModel(
                x: rect.left,
                y: rect.top,
                width: rect.width,
                height: rect.height,
              ))
          .toList();

      CvBoxOrigin? origin;
      if (usesUnifiedCv) {
        // One wound per assessment (verdasense.cv.v1).
        if (boxes.length != 1) {
          _fail(emit, UploadFailure.boxOutsidePhoto, 'One wound per check: keep exactly one box.');
          return;
        }
        final suggested = state.suggestedBox;
        if (event.origin == CvBoxOrigin.yoloConfirmed && suggested != null) {
          // Accepted unchanged: send YOLO's own box, not a UI round trip of it.
          origin = CvBoxOrigin.yoloConfirmed;
          boxes = [
            BoundingBoxModel(x: suggested.left, y: suggested.top, width: suggested.width, height: suggested.height),
          ];
        } else {
          origin = CvBoxOrigin.userDrawn;
        }
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '$timestamp.jpg';
      emit(state.copyWith(
        pendingBoxes: () => boxes,
        pendingImageName: () => fileName,
        decodedImageSize: () => Size(originalWidth, originalHeight),
        boxOrigin: () => origin,
        cvResult: () => null,
        assessment: () => null,
        savedWoundId: () => null,
        savedAssessment: () => null,
      ));
    } catch (e, st) {
      log('UploadBloc Error (preparing): $e\n$st');
      _fail(emit, UploadFailure.unexpected, e.toString());
      return;
    }
    await _analyseThenSave(emit);
  }

  bool get _busy => state.status == UploadStatus.saving;

  void _fail(Emitter<UploadState> emit, UploadFailure failure, String detail) {
    log('UploadBloc failure: ${failure.name} ($detail)');
    emit(state.copyWith(
      status: UploadStatus.error,
      phase: () => null,
      failure: () => failure,
      // For logs and older callers only; screens use [failure].
      errorMessage: detail,
    ));
  }

  /// The Space call with the held boxes, then the scale check and save.
  Future<void> _analyseThenSave(Emitter<UploadState> emit) async {
    final boxes = state.pendingBoxes;
    final fileName = state.pendingImageName;
    if (boxes == null || fileName == null) return;
    if (usesUnifiedCv) return _analyseUnified(emit);
    emit(state.copyWith(status: UploadStatus.saving, phase: () => UploadPhase.analysing, failure: () => null));
    try {
      final inference = await woundRepository.getSegmentationMask(
        imageFile: state.imageFile!,
        imageName: fileName,
        boxes: boxes,
      );
      emit(state.copyWith(pendingInference: () => inference));
    } catch (e, st) {
      log('UploadBloc Error (analysing): $e\n$st');
      _fail(emit, failureOf(e), e.toString());
      return;
    }
    await _checkThenSave(emit);
  }

  /// The scale check (decision AU), then save; or wait at the warning.
  Future<void> _checkThenSave(Emitter<UploadState> emit) async {
    final previous = previousCheckOf?.call(state.woundType ?? kDefaultWoundSite);
    final current = ScaleSample(
      pixelsPerCm: state.pixelsPerCm,
      maskPixels: state.pendingInference?.tissueComposition?.totalPixels,
    );
    if (scaleLooksInconsistent(previous: previous, current: current)) {
      emit(state.copyWith(status: UploadStatus.scaleWarning, phase: () => null));
      return;
    }
    await _saveOrReview(emit);
  }

  /// Saves the held result with the current scale. Never calls the Space.
  Future<void> _save(Emitter<UploadState> emit) async {
    final boxes = state.pendingBoxes;
    final fileName = state.pendingImageName;
    final inference = state.pendingInference;
    if (boxes == null || fileName == null || inference == null) return;
    if (usesUnifiedCv && state.assessment != null) return _saveWithAssessment(emit, boxes, fileName, inference);
    emit(state.copyWith(status: UploadStatus.saving, phase: () => UploadPhase.saving, failure: () => null));
    try {
      await woundRepository.saveWoundWithResults(
        originalImageFile: state.imageFile!,
        imageName: fileName,
        boxes: boxes,
        inference: inference,
        pixelsPerCm: state.pixelsPerCm,
        woundType: state.woundType,
      );
      log('UploadBloc: Successfully saved wound $fileName');
      emit(state.copyWith(status: UploadStatus.success, phase: () => null, pendingInference: () => null));
    } catch (e, st) {
      log('UploadBloc Error (saving): $e\n$st');
      _fail(emit, UploadFailure.savingFailed, e.toString());
    }
  }

  /// Unified CV save: the check (once), then its confirmed T.I.M.E.
  /// assessment. Success only when both are stored. If the assessment fails
  /// the check is kept and "Try again" stores just the assessment.
  Future<void> _saveWithAssessment(
      Emitter<UploadState> emit, List<BoundingBoxModel> boxes, String fileName, InferenceResult inference) async {
    emit(state.copyWith(status: UploadStatus.saving, phase: () => UploadPhase.saving, failure: () => null));
    var woundId = state.savedWoundId;
    if (woundId == null) {
      try {
        woundId = await woundRepository.saveWoundCheck(
          originalImageFile: state.imageFile!,
          imageName: fileName,
          boxes: boxes,
          inference: inference,
          pixelsPerCm: state.pixelsPerCm,
          woundType: state.woundType,
        );
        log('UploadBloc: saved check $fileName');
        emit(state.copyWith(savedWoundId: () => woundId));
      } catch (e, st) {
        log('UploadBloc Error (saving check): $e\n$st');
        return _fail(emit, UploadFailure.savingFailed, e.toString());
      }
    }
    try {
      final record = TimeAssessmentRecord.fromDraft(
        woundId: woundId,
        draft: state.assessment!,
        cv: state.cvResult,
        boxOrigin: state.boxOrigin?.wire,
        detectRequestId: state.boxOrigin == CvBoxOrigin.yoloConfirmed ? state.detection?.requestId : null,
      );
      final stored = await woundRepository.saveTimeAssessment(record);
      log('UploadBloc: saved T.I.M.E. assessment for check $woundId');
      emit(state.copyWith(
        status: UploadStatus.success,
        phase: () => null,
        pendingInference: () => null,
        savedAssessment: () => stored,
      ));
    } catch (e, st) {
      log('UploadBloc Error (saving assessment): $e\n$st');
      _fail(emit, UploadFailure.assessmentNotSaved, e.toString());
    }
  }

  /// "Try again": re-save the held result (no Space call), else re-send the
  /// same photo and boxes.
  Future<void> _onRetry(UploadRetryRequested event, Emitter<UploadState> emit) async {
    if (state.status != UploadStatus.error) return;
    if (state.pendingInference != null) {
      await _saveOrReview(emit);
    } else if (state.pendingBoxes != null) {
      await _analyseThenSave(emit);
    }
  }

  Future<void> _onScaleWarningAccepted(UploadScaleWarningAccepted event, Emitter<UploadState> emit) async {
    if (state.status != UploadStatus.scaleWarning) return;
    await _saveOrReview(emit);
  }

  void _onScaleRedrawRequested(UploadScaleRedrawRequested event, Emitter<UploadState> emit) {
    if (state.status != UploadStatus.scaleWarning) return;
    emit(state.copyWith(status: UploadStatus.redrawingScale));
  }

  /// The redrawn scale: check again (the warning may fire again), then save
  /// the held result with it.
  Future<void> _onScaleRedrawConfirmed(UploadScaleRedrawConfirmed event, Emitter<UploadState> emit) async {
    if (state.status != UploadStatus.redrawingScale) return;
    emit(state.copyWith(pixelsPerCm: event.pixelsPerCm));
    await _checkThenSave(emit);
  }

  /// Back to Step 1 for a new photo; the wound site and the list are kept.
  void _onRetake(UploadRetakeRequested event, Emitter<UploadState> emit) {
    emit(UploadState(woundType: state.woundType, categories: state.categories));
  }

  // ------------------------------------------------------------------ unified CV

  /// YOLO first (POST /v1/cv/detect). Runs once per photo: rebuilds and repeat
  /// events don't call it again unless [UploadDetectRequested.retry].
  Future<void> _onDetectRequested(UploadDetectRequested event, Emitter<UploadState> emit) async {
    final client = cvClient, file = state.imageFile;
    if (client == null || file == null) return;
    if (state.detectStatus == CvDetectStatus.detecting) return;
    final done = state.detectedImagePath == file.path && state.detectStatus != CvDetectStatus.idle;
    if (done && !(event.retry && state.detectStatus == CvDetectStatus.failed)) return;
    emit(state.copyWith(
      detectStatus: CvDetectStatus.detecting,
      detectedImagePath: () => file.path,
      detectFailure: () => null,
      suggestedBox: () => null,
    ));
    try {
      final decoded = await decodeImageFromList(await file.readAsBytes());
      final size = Size(decoded.width.toDouble(), decoded.height.toDouble());
      final call = await client.detect(file);
      if (state.imageFile?.path != file.path) return; // photo replaced meanwhile
      final r = call.result;
      log('UploadBloc: detect ${r.status.name} in ${call.elapsed.inMilliseconds} ms '
          '(backend ${r.timingsMs['backend_total']?.round()} ms)');
      final box = r.detection?.status == CvStageStatus.ok ? r.detection?.box : null;
      if (box == null) {
        emit(state.copyWith(detectStatus: CvDetectStatus.notFound, detection: () => r, decodedImageSize: () => size));
        return;
      }
      // The backend's pixels -> the app's decoded pixels (same EXIF-oriented
      // photo; the backend may have downscaled it). A different aspect ratio
      // means a different orientation: don't guess, let the user draw.
      if (((box.imageWidth / box.imageHeight) - (size.width / size.height)).abs() > 0.01 * (size.width / size.height)) {
        emit(state.copyWith(
            detectStatus: CvDetectStatus.failed, detectFailure: () => UploadFailure.rejected, detection: () => r));
        return;
      }
      final px = box.scaledTo(size.width, size.height);
      emit(state.copyWith(
        detectStatus: CvDetectStatus.suggested,
        detection: () => r,
        decodedImageSize: () => size,
        suggestedBox: () => Rect.fromLTRB(px.x1, px.y1, px.x2, px.y2),
      ));
    } on CvApiException catch (e) {
      log('UploadBloc: detect failed: ${e.kind.name}');
      emit(state.copyWith(detectStatus: CvDetectStatus.failed, detectFailure: () => failureOfCv(e)));
    } catch (e, st) {
      log('UploadBloc: detect error: $e\n$st');
      emit(state.copyWith(detectStatus: CvDetectStatus.failed, detectFailure: () => UploadFailure.unexpected));
    }
  }

  /// POST /v1/cv/analyze with the one confirmed box (YOLO isn't run again),
  /// then the existing scale check, then the T.I.M.E. review.
  Future<void> _analyseUnified(Emitter<UploadState> emit) async {
    final client = cvClient!, file = state.imageFile!, size = state.decodedImageSize;
    final b = state.pendingBoxes!.single;
    if (size == null) return _fail(emit, UploadFailure.unexpected, 'Photo size unknown.');
    emit(state.copyWith(status: UploadStatus.saving, phase: () => UploadPhase.analysing, failure: () => null));
    try {
      final call = await client.analyze(
        file,
        box: PixelBox(x1: b.x, y1: b.y, x2: b.x + b.width, y2: b.y + b.height, imageWidth: size.width, imageHeight: size.height),
        origin: state.boxOrigin ?? CvBoxOrigin.userDrawn,
        detectRequestId: state.detection?.requestId,
        pixelsPerCm: state.pixelsPerCm,
      );
      final r = call.result;
      log('UploadBloc: analyze ${r.status.name} in ${call.elapsed.inMilliseconds} ms '
          '(backend ${r.timingsMs['backend_total']?.round()} ms)');
      final inference = CvInferenceAdapter.toInferenceResult(r, appImageWidth: size.width, appImageHeight: size.height);
      emit(state.copyWith(pendingInference: () => inference, cvResult: () => r));
    } on CvApiException catch (e) {
      log('UploadBloc: analyze failed: ${e.kind.name}');
      return _fail(emit, failureOfCv(e), e.toString());
    } on CvUnusableResult catch (e) {
      log('UploadBloc: analyze result unusable: ${e.reason.name}');
      return _fail(
          emit, e.reason == CvUnusableReason.outlineRejected ? UploadFailure.noWound : UploadFailure.rejected, e.toString());
    } catch (e, st) {
      // Anything else (e.g. the photo can't be read): a readable failure with
      // "Try again", never a screen stuck on the progress view.
      log('UploadBloc Error (analysing, unified): $e\n$st');
      return _fail(emit, UploadFailure.unexpected, e.toString());
    }
    await _checkThenSave(emit);
  }

  /// Unified CV: stop at the review until the user has confirmed the
  /// assessment; otherwise (legacy, or already confirmed) save.
  Future<void> _saveOrReview(Emitter<UploadState> emit) async {
    if (usesUnifiedCv && state.assessment == null) {
      emit(state.copyWith(status: UploadStatus.reviewing, phase: () => null, failure: () => null));
      return;
    }
    await _save(emit);
  }

  Future<void> _onAssessmentConfirmed(UploadAssessmentConfirmed event, Emitter<UploadState> emit) async {
    final canSave = state.status == UploadStatus.reviewing ||
        (state.status == UploadStatus.error &&
            (state.failure == UploadFailure.savingFailed || state.failure == UploadFailure.assessmentNotSaved));
    if (!canSave || state.pendingInference == null || !event.assessment.validate().isReady) return;
    emit(state.copyWith(assessment: () => event.assessment));
    await _save(emit);
  }

  /// The failure kind for a unified CV API error. Never shown as text.
  static UploadFailure failureOfCv(CvApiException e) => switch (e.kind) {
        CvApiErrorKind.notSignedIn || CvApiErrorKind.unauthorized => UploadFailure.signedOut,
        CvApiErrorKind.serviceUnavailable => UploadFailure.serviceUnavailable,
        CvApiErrorKind.connection => UploadFailure.noConnection,
        CvApiErrorKind.timeout => UploadFailure.timedOut,
        CvApiErrorKind.badRequest || CvApiErrorKind.badResponse => UploadFailure.rejected,
      };

  /// The failure kind for an error from the Space call. Never shown as text.
  static UploadFailure failureOf(Object e) {
    if (e is SocketException || e is HttpException) return UploadFailure.noConnection;
    if (e is TimeoutException) return UploadFailure.timedOut;
    final msg = e.toString();
    if (msg.contains('Confidence too low')) return UploadFailure.noWound;
    if (msg.contains('upload timed out') || msg.contains('did not respond')) return UploadFailure.timedOut;
    // A sleeping Space answers 503 while it starts.
    if (msg.contains('503')) return UploadFailure.timedOut;
    if (msg.contains('Failed host lookup') || msg.contains('Connection refused') || msg.contains('Network is unreachable')) {
      return UploadFailure.noConnection;
    }
    if (msg.contains('Gradio upload failed') ||
        msg.contains('Segmentation API rejected') ||
        msg.contains('No complete result found') ||
        msg.contains('Missing image paths') ||
        msg.contains('missing image paths') ||
        msg.contains('Failed to fetch')) {
      return UploadFailure.rejected;
    }
    return UploadFailure.unexpected;
  }

  // Clears everything
  void _onReset(UploadReset event, Emitter<UploadState> emit) {
    emit(const UploadState.initial());
  }
}


