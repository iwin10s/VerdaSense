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

  UploadBloc({required this.woundRepository, this.previousCheckOf}) : super(const UploadState.initial()) {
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
    emit(state.copyWith(imageFile: event.imageFile));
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

      final boxes = insidePhoto
          .map((rect) => BoundingBoxModel(
                x: rect.left,
                y: rect.top,
                width: rect.width,
                height: rect.height,
              ))
          .toList();

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '$timestamp.jpg';
      emit(state.copyWith(pendingBoxes: () => boxes, pendingImageName: () => fileName));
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
    await _save(emit);
  }

  /// Saves the held result with the current scale. Never calls the Space.
  Future<void> _save(Emitter<UploadState> emit) async {
    final boxes = state.pendingBoxes;
    final fileName = state.pendingImageName;
    final inference = state.pendingInference;
    if (boxes == null || fileName == null || inference == null) return;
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

  /// "Try again": re-save the held result (no Space call), else re-send the
  /// same photo and boxes.
  Future<void> _onRetry(UploadRetryRequested event, Emitter<UploadState> emit) async {
    if (state.status != UploadStatus.error) return;
    if (state.pendingInference != null) {
      await _save(emit);
    } else if (state.pendingBoxes != null) {
      await _analyseThenSave(emit);
    }
  }

  Future<void> _onScaleWarningAccepted(UploadScaleWarningAccepted event, Emitter<UploadState> emit) async {
    if (state.status != UploadStatus.scaleWarning) return;
    await _save(emit);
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


