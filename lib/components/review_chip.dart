import 'package:flutter/material.dart';

import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/status_chip.dart';

/// Whether a clinician has reviewed a check (component_inventory.md C16).
/// Until doctor review exists in the backend, screens pass [awaitingReview].
enum ReviewStatus { reviewed, awaitingReview }

/// Review state of a check (C16). Replaces Stitch's colour-only amber dot.
/// The review date belongs to DoctorNoteCard's byline, not this chip.
class ReviewChip extends StatelessWidget {
  const ReviewChip({
    super.key,
    required this.status,
    this.doctorName,
    this.size = ChipSize.sm,
  });

  final ReviewStatus status;

  /// The reviewer's display name from data, shown after "Dr. ". When it's
  /// missing the chip reads just "Reviewed".
  final String? doctorName;
  final ChipSize size;

  String get label => switch (status) {
        ReviewStatus.reviewed => switch (formatDoctorName(doctorName)) {
            final String name => 'Reviewed · $name',
            null => 'Reviewed',
          },
        ReviewStatus.awaitingReview => 'Awaiting review',
      };

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      ReviewStatus.reviewed => StatusChip(
          label: label,
          icon: Icons.verified,
          tone: StatusTone.success,
          size: size,
        ),
      ReviewStatus.awaitingReview => StatusChip(
          label: label,
          icon: Icons.schedule,
          tone: StatusTone.warning,
          size: size,
        ),
    };
  }
}
