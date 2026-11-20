part of 'upload_bloc.dart';

// Events representing user's actions in the wound image upload flow.
abstract class UploadEvent extends Equatable {
  const UploadEvent();

  @override
  List<Object?> get props => [];
}

// Source type (camera or gallery)
enum UploadSource { camera, gallery }

// User pick camera or gallery
// Stores where the image comes from
class UploadSourceSelected extends UploadEvent {
  final UploadSource source;
  const UploadSourceSelected(this.source);

  @override
  List<Object?> get props => [source];
}

// User takes/selects a photo
// Store the image file in state
class UploadImageCaptured extends UploadEvent {
  final File imageFile;
  const UploadImageCaptured(this.imageFile);

  @override
  List<Object?> get props => [imageFile.path];
}

// User deletes a drawn region
// Remove a specific bounding box by index
class UploadBoundingBoxRemoved extends UploadEvent {
  final int index;
  const UploadBoundingBoxRemoved(this.index);

  @override
  List<Object?> get props => [index];
}

// User confirms the bounding boxes are ready
class UploadBoundingBoxesConfirmed extends UploadEvent {
  const UploadBoundingBoxesConfirmed();
}

// User hits "Save" triggering saving/uploading to Supabase
class UploadSaved extends UploadEvent {
  final List<Rect> boxes;

  /// Unified CV only: whether the box is the YOLO suggestion accepted as is.
  final CvBoxOrigin? origin;
  const UploadSaved(this.boxes, {this.origin});

  @override
  List<Object?> get props => [boxes, origin];
}

/// Unified CV: ask the backend's YOLO for a suggested box for the current
/// photo. Ignored while one is running or already done for this photo,
/// unless [retry].
class UploadDetectRequested extends UploadEvent {
  final bool retry;
  const UploadDetectRequested({this.retry = false});

  @override
  List<Object?> get props => [retry];
}

/// Unified CV: the user confirmed or corrected every T.I.M.E. field; save the
/// check.
class UploadAssessmentConfirmed extends UploadEvent {
  final TimeAssessmentDraft assessment;
  const UploadAssessmentConfirmed(this.assessment);

  @override
  List<Object?> get props => [assessment];
}

// User restarts flow
class UploadReset extends UploadEvent {
  const UploadReset();
}


class UploadUiImageSizeUpdated extends UploadEvent {
  final double width;
  final double height;
  const UploadUiImageSizeUpdated(this.width, this.height);

  @override
  List<Object?> get props => [width, height];
}

class UploadReferenceScaleSet extends UploadEvent {
  final double pixelsPerCm;
  UploadReferenceScaleSet(this.pixelsPerCm);
}

class UploadWoundTypeSet extends UploadEvent {
  final String woundType;
  const UploadWoundTypeSet(this.woundType);

  @override
  List<Object?> get props => [woundType];
}

class UploadCategoriesFetchRequested extends UploadEvent {
  const UploadCategoriesFetchRequested();
}

class UploadCategoryAdded extends UploadEvent {
  final String category;
  const UploadCategoryAdded(this.category);

  @override
  List<Object?> get props => [category];
}

/// Analyse: "Try again" after an error. Re-saves the held AI result when the
/// save failed (no second Space call); otherwise re-sends the same photo and
/// boxes (decision AU).
class UploadRetryRequested extends UploadEvent {
  const UploadRetryRequested();
}

/// Scale warning: "Save anyway".
class UploadScaleWarningAccepted extends UploadEvent {
  const UploadScaleWarningAccepted();
}

/// Scale warning: "Redraw reference line" (the AI result is kept).
class UploadScaleRedrawRequested extends UploadEvent {
  const UploadScaleRedrawRequested();
}

/// Set scale after a redraw: the new scale. Re-runs the check, then saves
/// the held result with it (no second Space call).
class UploadScaleRedrawConfirmed extends UploadEvent {
  final double pixelsPerCm;
  const UploadScaleRedrawConfirmed(this.pixelsPerCm);

  @override
  List<Object?> get props => [pixelsPerCm];
}

/// "Retake photo": back to Step 1 with the wound site kept; everything about
/// the photo is cleared.
class UploadRetakeRequested extends UploadEvent {
  const UploadRetakeRequested();
}
