import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/appointment_links.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Home's appointment section (Stitch Home, decision AQ): the next
/// appointment as `AppointmentCard.highlight`, or the "No upcoming
/// appointments" card.
class NextAppointmentSection extends StatelessWidget {
  const NextAppointmentSection({
    super.key,
    required this.appointment,
    this.clinic,
    required this.now,
    required this.onView,
    required this.onBook,
    this.openLink = openAppointmentLink,
  });

  /// The soonest confirmed appointment that hasn't ended; null shows the
  /// empty card.
  final Appointment? appointment;
  final ClinicSettings? clinic;

  /// For "Today" / "Booked".
  final DateTime now;

  /// Tapping the card: the Appointments tab.
  final VoidCallback onView;

  /// "Book one": the Book screen.
  final VoidCallback onBook;

  /// Opens Meet / maps / phone links (injectable for tests).
  final Future<bool> Function(Uri uri) openLink;

  static const String emptyTitle = 'No upcoming appointments';
  static const String emptyMessage = 'Book a check with your clinic.';
  static const String bookLabel = 'Book one';
  static const String noLinkNote = 'The link is in your calendar invite.';
  static const String joinCallLabel = 'Join call';
  static const String directionsLabel = 'Directions';
  static const String callClinicLabel = 'Call clinic';
  static const String linkFailedMessage = "Couldn't open that on this phone.";

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    if (a == null) return _empty();

    final type = cardTypeOf(a);
    final join = joinCallUri(a);
    final directions = directionsUri(a, clinic);
    final call = callClinicUri(clinic);

    Future<void> open(Uri uri) async {
      final messenger = ScaffoldMessenger.of(context);
      if (!await openLink(uri)) {
        messenger.showSnackBar(const SnackBar(content: Text(linkFailedMessage)));
      }
    }

    AppButton action(String label, IconData icon, Uri uri) => AppButton(
          label: label,
          leading: Icon(icon),
          variant: AppButtonVariant.text,
          size: AppButtonSize.compact,
          expand: false,
          onPressed: () => open(uri),
        );

    final actions = [
      if (join != null) action(joinCallLabel, Icons.videocam_outlined, join),
      if (directions != null) action(directionsLabel, Icons.directions_outlined, directions),
      if (call != null) action(callClinicLabel, Icons.call_outlined, call),
    ];

    return AppointmentCard(
      variant: AppointmentCardVariant.highlight,
      start: appointmentStart(a),
      status: cardStatusOf(a, now),
      type: type,
      clinicName: clinic?.name,
      location: a.location ?? clinic?.address,
      note: type == AppointmentCardType.video && join == null ? noLinkNote : null,
      actions: actions.isEmpty ? null : Wrap(spacing: AppSpacing.xs, children: actions),
      onTap: onView,
    );
  }

  Widget _empty() {
    return AppCard(
      padding: AppCardPadding.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(icon: Icons.event_outlined),
              const SizedBox(width: AppSpacing.smd),
              Expanded(
                child: Text(emptyTitle, style: AppTypography.titleMd.copyWith(color: AppColors.textHeading)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smd),
          Text(emptyMessage, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: bookLabel,
              onPressed: onBook,
              variant: AppButtonVariant.tonal,
              size: AppButtonSize.compact,
              expand: false,
            ),
          ),
        ],
      ),
    );
  }
}
