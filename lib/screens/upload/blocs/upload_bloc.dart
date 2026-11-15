import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:ui' show Rect, Size;

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/cupertino.dart';
import 'package:wound_repository/wound_repository.dart';
import 'package:verdasense/measurement/measurement.dart';

part 'upload_event.dart';
part 'upload_state.dart';

/// Bloc driving the Upload module flow from selecting source to bounding box.
class UploadBloc extends Bloc<UploadEvent, UploadState> {

  final WoundRepository woundRepository;

  /// Shown when every drawn box lies outside the photo (decision AK).
  static const String noBoxOnPhotoMessage = 'Draw the box over the wound in the photo';

  UploadBloc({required this.woundRepository}) : super(const UploadState.initial()) {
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
    if (state.imageFile == null) {
      emit(state.copyWith(status: UploadStatus.error, errorMessage: 'No image selected'));
      return;
    }
    
    if (event.boxes.isEmpty) {
      emit(state.copyWith(status: UploadStatus.error, errorMessage: 'Please draw a bounding box around the wound'));
      return;
    }

    if (state.uiImageWidth == null || state.uiImageHeight == null) {
      emit(state.copyWith(status: UploadStatus.error, errorMessage: 'UI error: Image dimensions not captured.'));
      return;
    }

    emit(state.copyWith(status: UploadStatus.saving));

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
        emit(state.copyWith(status: UploadStatus.error, errorMessage: noBoxOnPhotoMessage));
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

      final inferenceResult = await woundRepository.getSegmentationMask(
        imageFile: state.imageFile!,
        imageName: fileName,
        boxes: boxes
      );

      await woundRepository.saveWoundWithResults(
        originalImageFile: state.imageFile!,
        imageName: fileName,
        boxes: boxes,
        inference: inferenceResult,
        pixelsPerCm: state.pixelsPerCm,
        woundType: state.woundType,
      );

      log('UploadBloc: Successfully saved wound $fileName');
      emit(state.copyWith(status: UploadStatus.success));

    } catch (e, st) {
      log('UploadBloc Error: $e\n$st');
      emit(state.copyWith(status: UploadStatus.error, errorMessage: _humanizeError(e)));
    }
  }

  static String _humanizeError(Object e) {
    if (e is SocketException || e is HttpException) {
      return 'Could not reach the analysis server. Check your internet connection and try again.';
    }
    if (e is TimeoutException) {
      return 'The analysis server is taking too long to respond. Please try again in a moment.';
    }
    final msg = e.toString();
    if (msg.contains('Confidence too low')) {
      return 'No wound detected. Try drawing the bounding box more tightly around the wound.';
    }
    if (msg.contains('upload timed out') || msg.contains('did not respond')) {
      return 'The analysis server is unavailable. Please try again later.';
    }
    if (msg.contains('Gradio upload failed') || msg.contains('Segmentation API rejected')) {
      return 'The analysis server rejected the request. Please try again.';
    }
    if (msg.contains('No complete result found')) {
      return 'Analysis completed without a result. Please try again.';
    }
    if (msg.contains('Missing image paths') || msg.contains('Failed to fetch')) {
      return 'Failed to retrieve analysis results. Please try again.';
    }
    return 'Something went wrong during analysis. Please try again.';
  }

  // Clears everything
  void _onReset(UploadReset event, Emitter<UploadState> emit) {
    emit(const UploadState.initial());
  }
}


