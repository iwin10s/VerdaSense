import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Home's next-appointment card, **interim until Batch 8**, when
/// `AppointmentCard.highlight` replaces it and this file is deleted
/// (component_inventory.md R2, decision AI).
class NextAppointmentSection extends StatelessWidget {
  const NextAppointmentSection({
    super.key,
    required this.startsAt,
    this.clinicName,
    required this.onView,
    required this.onBook,
  });

  /// Start of the next booked appointment; null shows the empty card.
  final DateTime? startsAt;

  /// Hidden when null or empty.
  final String? clinicName;

  /// "View": the Appointments tab.
  final VoidCallback onView;

  /// "Book one": the Appointments tab (option A, decision AI).
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final start = startsAt;
    final clinic = clinicName?.trim();
    return AppCard(
      padding: AppCardPadding.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(icon: Icons.event),
              const SizedBox(width: AppSpacing.smd),
              Expanded(
                child: Text(
                  start == null ? 'No upcoming appointments' : 'Next appointment',
                  style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
                ),
              ),
              if (start != null) ...[
                const SizedBox(width: AppSpacing.sm),
                const StatusChip(
                  label: 'Booked',
                  icon: Icons.check,
                  tone: StatusTone.success,
                  size: ChipSize.sm,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.smd),
          if (start == null)
            Text(
              'Book a check with your clinic.',
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            )
          else ...[
            Text(
              formatDateTime(start),
              style: AppTypography.bodyLg.copyWith(
                color: AppColors.textBody,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (clinic != null && clinic.isNotEmpty)
              Text(
                clinic,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
          ],
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: start == null ? 'Book one' : 'View',
              onPressed: start == null ? onBook : onView,
              variant: start == null ? AppButtonVariant.tonal : AppButtonVariant.secondary,
              size: AppButtonSize.compact,
              expand: false,
            ),
          ),
        ],
      ),
    );
  }
}
