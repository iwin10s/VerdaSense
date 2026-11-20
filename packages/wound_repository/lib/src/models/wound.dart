import '../entities/wound_entity.dart';
import 'bbox.dart';
import 'tissue_composition.dart';

/// App-level model for WoundImage
class WoundImageModel {
  /// Primary key of the `wounds` row (as text); null for unsaved checks.
  final String? id;
  String userId;
  String imageUrl; // Signed URL for the original image
  String? overlayUrl; // Signed URL for the overlay image
  String? tissueUrl; // Signed URL for the tissue classification image
  String? maskUrl; // Signed URL for the binary mask image
  String originalImageName; // Original filename (e.g., "1234567890.jpg")
  List<BoundingBoxModel> boxes;
  DateTime? createdAt;
  String? woundType;
  double? pixelsPerCm;
  TissueComposition? tissueComposition;

  WoundImageModel({
    this.id,
    required this.userId,
    required this.imageUrl,
    this.overlayUrl,
    this.tissueUrl,
    this.maskUrl,
    required this.originalImageName,
    required this.boxes,
    this.createdAt,
    this.woundType,
    this.pixelsPerCm,
    this.tissueComposition,
  });

  /// Convert model to entity for DB/storage
  WoundImageEntity toEntity() {
    return WoundImageEntity(
      userId: userId,
      imageUrl: originalImageName, // Use original filename for entity
      boxes: boxes.map((b) => b.toEntity()).toList(),
      woundType: woundType,
      tissueComposition: tissueComposition,
    );
  }

  /// Create model from entity
  /// Note: imageUrl should be set to the signed URL, and originalImageName to the entity's imageUrl
  static WoundImageModel fromEntity(
    WoundImageEntity entity, {
    String? signedImageUrl,
  }) {
    return WoundImageModel(
      id: entity.id,
      userId: entity.userId,
      imageUrl: signedImageUrl ?? entity.imageUrl,
      originalImageName: entity.imageUrl, // Preserve original filename
      boxes: entity.boxes.map((b) => BoundingBoxModel.fromEntity(b)).toList(),
      createdAt: entity.createdAt,
      woundType: entity.woundType,
      pixelsPerCm: entity.pixelsPerCm,
      tissueComposition: entity.tissueComposition,
    );
  }

  @override
  String toString() {
    return 'WoundImageModel(userId: $userId, imageUrl: $imageUrl, originalImageName: $originalImageName, boxes: $boxes, createdAt: $createdAt)';
  }
}
