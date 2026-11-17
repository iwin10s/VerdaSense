import 'package:flutter/material.dart';

import 'package:verdasense/components/app_card.dart';
import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/icon_tile.dart';
import 'package:verdasense/components/status_chip.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Look of an [AppointmentCard] (component_inventory.md C32).
enum AppointmentCardVariant {
  /// Appointments tab: date badge, weekday + time, clinic, type, status,
  /// then an actions row.
  list,

  /// Home "Next appointment": icon tile header, date-time row, place row.
  highlight,
}

/// An appointment's status as shown (the screen maps it from the entity).
/// Named `AppointmentCardStatus` because `AppointmentStatus` is the BLoC's.
/// [past] covers every appointment that has ended, whatever the database
/// says: the app never claims a visit was "Completed" (decision AQ).
enum AppointmentCardStatus { booked, today, past, cancelled }

/// In clinic or video call (decision AP). The screen maps a missing type to
/// [inClinic].
enum AppointmentCardType { inClinic, video }

/// One appointment (C32). Plain values in, callbacks and an [actions] slot
/// out; the screen launches maps, calls and Meet links.
///
/// - [clinicName] / [location]: lines hidden when null or empty.
/// - [note]: optional neutral line under the details (e.g. "The link is in
///   your calendar invite").
/// - Status and type are always a label with an icon, never colour alone.
/// - The details read as one screen-reader node; actions stay separate.
class AppointmentCard extends StatelessWidget {
  const AppointmentCard({
    super.key,
    required this.start,
    required this.status,
    required this.type,
    this.variant = AppointmentCardVariant.list,
    this.clinicName,
    this.location,
    this.note,
    this.actions,
    this.onTap,
  });

  /// Local start time of the appointment.
  final DateTime start;
  final AppointmentCardStatus status;
  final AppointmentCardType type;
  final AppointmentCardVariant variant;
  final String? clinicName;
  final String? location;
  final String? note;

  /// A row of `AppButton.text` actions (Join call / Directions / Reschedule /
  /// Cancel / Call clinic). Shown under a divider; it should wrap.
  final Widget? actions;
  final VoidCallback? onTap;

  static const String highlightTitle = 'Next appointment';

  /// Above this text scale the status chip moves under the details instead
  /// of beside them (beside overflows at 360pt, text scale 2.0).
  static const double _chipBesideMaxScale = 1.3;

  static (String, IconData, StatusTone) statusLook(AppointmentCardStatus s) => switch (s) {
        AppointmentCardStatus.booked => ('Booked', Icons.check_circle_outline, StatusTone.success),
        AppointmentCardStatus.today => ('Today', Icons.today_outlined, StatusTone.primary),
        AppointmentCardStatus.past => ('Past', Icons.history, StatusTone.neutral),
        AppointmentCardStatus.cancelled => ('Cancelled', Icons.cancel_outlined, StatusTone.neutral),
      };

  static (String, IconData) typeLook(AppointmentCardType t) => switch (t) {
        AppointmentCardType.inClinic => ('In clinic', Icons.location_on_outlined),
        AppointmentCardType.video => ('Video call', Icons.videocam_outlined),
      };

  static String? _clean(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

  /// What screen readers hear for the details.
  String get semanticsLabel {
    final (statusLabel, _, _) = statusLook(status);
    final (typeLabel, _) = typeLook(type);
    return [
      if (variant == AppointmentCardVariant.highlight) highlightTitle,
      '${formatWeekday(start)} ${formatDate(start)}, ${formatTime(start)}',
      ?_clean(clinicName),
      typeLabel,
      if (type == AppointmentCardType.inClinic) ?_clean(location),
      statusLabel,
      ?_clean(note),
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusIcon, statusTone) = statusLook(status);
    final chip = StatusChip(
      label: statusLabel,
      icon: statusIcon,
      tone: statusTone,
      size: ChipSize.sm,
      outlined: true,
    );
    final chipBeside = MediaQuery.textScalerOf(context).scale(14) <= 14 * _chipBesideMaxScale;

    final details = variant == AppointmentCardVariant.list
        ? _ListDetails(card: this, chip: chip, chipBeside: chipBeside)
        : _HighlightDetails(card: this, chip: chip, chipBeside: chipBeside);

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: semanticsLabel,
            excludeSemantics: true,
            child: details,
          ),
          if (actions != null) ...[
            const SizedBox(height: AppSpacing.smd),
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
            const SizedBox(height: AppSpacing.xs),
            actions!,
          ],
        ],
      ),
    );
  }
}

/// An icon + text line (type, place, note).
class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text, this.color = AppColors.textSecondary});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: AppTypography.bodyMd.copyWith(color: color))),
      ],
    );
  }
}

class _ListDetails extends StatelessWidget {
  const _ListDetails({required this.card, required this.chip, required this.chipBeside});

  final AppointmentCard card;
  final Widget chip;
  final bool chipBeside;

  @override
  Widget build(BuildContext context) {
    final start = card.start;
    final clinic = AppointmentCard._clean(card.clinicName);
    final location = AppointmentCard._clean(card.location);
    final note = AppointmentCard._clean(card.note);
    final (typeLabel, typeIcon) = AppointmentCard.typeLook(card.type);
    // In clinic → "In clinic · <address>"; video calls never show an address.
    final typeText = card.type == AppointmentCardType.inClinic && location != null
        ? '$typeLabel · $location'
        : typeLabel;

    final badge = Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: const BoxDecoration(color: AppColors.surfaceSelected, borderRadius: AppRadii.mdAll),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${start.toLocal().day}', style: AppTypography.metricDisplay.copyWith(color: AppColors.primary, height: 1)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            formatMonthAbbr(start).toUpperCase(),
            style: AppTypography.labelSm.copyWith(color: AppColors.primaryPressed),
          ),
        ],
      ),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${formatWeekdayShort(start)} · ${formatTime(start)}',
          style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
        ),
        if (clinic != null) ...[
          const SizedBox(height: 2),
          Text(clinic, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
        ],
        const SizedBox(height: AppSpacing.xs),
        _IconLine(icon: typeIcon, text: typeText),
        if (note != null) ...[
          const SizedBox(height: AppSpacing.xs),
          _IconLine(icon: Icons.info_outline, text: note),
        ],
        if (!chipBeside) ...[
          const SizedBox(height: AppSpacing.sm),
          chip,
        ],
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        badge,
        const SizedBox(width: AppSpacing.smd),
        Expanded(child: info),
        if (chipBeside) ...[
          const SizedBox(width: AppSpacing.sm),
          chip,
        ],
      ],
    );
  }
}

class _HighlightDetails extends StatelessWidget {
  const _HighlightDetails({required this.card, required this.chip, required this.chipBeside});

  final AppointmentCard card;
  final Widget chip;
  final bool chipBeside;

  @override
  Widget build(BuildContext context) {
    final start = card.start;
    final clinic = AppointmentCard._clean(card.clinicName);
    final location = AppointmentCard._clean(card.location);
    final note = AppointmentCard._clean(card.note);
    final (typeLabel, typeIcon) = AppointmentCard.typeLook(card.type);
    final isVideo = card.type == AppointmentCardType.video;

    // Where: video → "Video call" (+ clinic); in clinic → clinic, address.
    final place = isVideo
        ? [typeLabel, ?clinic].join(' · ')
        : ([?clinic, ?location].isEmpty ? typeLabel : [?clinic, ?location].join(', '));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const IconTile(icon: Icons.event_outlined),
            const SizedBox(width: AppSpacing.smd),
            Expanded(
              child: Text(
                AppointmentCard.highlightTitle,
                style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
              ),
            ),
            if (chipBeside) ...[
              const SizedBox(width: AppSpacing.sm),
              chip,
            ],
          ],
        ),
        if (!chipBeside) ...[
          const SizedBox(height: AppSpacing.sm),
          chip,
        ],
        const SizedBox(height: AppSpacing.smd),
        _IconLine(
          icon: Icons.schedule,
          text: '${formatWeekdayDate(start)} · ${formatTime(start)}',
          color: AppColors.textHeading,
        ),
        const SizedBox(height: AppSpacing.xs),
        _IconLine(icon: typeIcon, text: place),
        if (note != null) ...[
          const SizedBox(height: AppSpacing.xs),
          _IconLine(icon: Icons.info_outline, text: note),
        ],
      ],
    );
  }
}
