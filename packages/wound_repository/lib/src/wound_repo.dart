import 'dart:io';
import 'dart:typed_data';

import 'package:wound_repository/src/models/inference_results.dart';

import 'cv/time_assessment_record.dart';
import 'models/models.dart';

abstract class WoundRepository {
  
  // Upload original wound image + results from Gradio 
  Future<void> saveWoundWithResults({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  });

  /// Same save as [saveWoundWithResults], returning the new `wounds.id` (as
  /// text) so a T.I.M.E. assessment can be linked to exactly this check.
  Future<String> saveWoundCheck({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  });

  /// Stores the confirmed assessment of check [TimeAssessmentRecord.woundId].
  /// Safe to retry: a check holds at most one assessment, and when one is
  /// already stored (an earlier attempt succeeded) that one is returned.
  Future<TimeAssessmentRecord> saveTimeAssessment(TimeAssessmentRecord record);

  /// The stored assessment of check [woundId], or null when it has none
  /// (e.g. checks saved before T.I.M.E. persistence).
  Future<TimeAssessmentRecord?> getTimeAssessment(String woundId);

  /// Stream of all of the user's checks, newest first. **Photo URL only**
  /// (`imageUrl`); `overlayUrl`, `tissueUrl` and `maskUrl` are null here.
  /// Screens that show those call [signLayers] for the checks they show.
  Stream<List<WoundImageModel>> getWounds();

  /// Copies of [checks] with signed links for [layers] (one batch request).
  /// A file that doesn't exist gives null for that layer (no error); layers
  /// not asked for keep their current value.
  Future<List<WoundImageModel>> signLayers(List<WoundImageModel> checks, Set<WoundLayer> layers);

  // Update bounding boxes for an existing wound image
  Future<void> updateBoundingBoxes(
    {
      required String woundId,
      required List<BoundingBoxModel> boxes,
    }
  );

  // Delete a wound image
  Future<void> deleteWound(String woundId);

  // Get the segmentation mask and overlay images's byte from Gradio for displaying directly
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  });

  // Get the overlay image URL for a given image name
  Future<String?> getOverlayUrl(String imageName);

  // Get the segmentation mask URL for a given image name
  Future<String?> getMaskUrl(String imageName);

  // Get the tissue classification URL for a given image name
  Future<String?> getTissueUrl(String imageName);

  /// Save a comparison result between two wounds, optionally with a pre-generated
  /// overlay mask image.
  Future<WoundComparisonModel> saveComparison({
    required String previousImageName,
    required String currentImageName,
    required DateTime? previousDate,
    required DateTime? currentDate,
    required double sizeChangePct,
    Uint8List? overlayBytes,
  });

  /// Stream of comparison records for the current user, ordered by most recent.
  Stream<List<WoundComparisonModel>> getComparisons();

  /// Stream of the doctors' notes on the current user's checks, newest
  /// first, with author and editor display names. Updates when a doctor
  /// writes or edits a note (realtime on `doctor_notes`).
  Stream<List<DoctorNote>> watchDoctorNotes();

  /// Get wounds by their image names (for loading saved comparisons)
  Future<List<WoundImageModel>> getWoundsByImageNames(List<String> imageNames);

  /// Get signed URL for a saved overlay mask from storage path
  Future<String?> getOverlayMaskUrl(String overlayPath);

  /// Get unique wound categories used by the current user
  Future<List<String>> getWoundCategories();
}