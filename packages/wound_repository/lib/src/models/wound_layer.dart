/// The stored image files of one check (each signed separately).
enum WoundLayer {
  /// The original photo (`original_wound/<name>`).
  photo,

  /// The outline overlay (`overlay_wound/<name>_overlay.webp`).
  outline,

  /// The tissue classification map (`tissue_classification/<name>_tissue.webp`).
  tissueMap,

  /// The binary segmentation mask (`segmentation_mask/<name>_mask.webp`).
  mask,
}
