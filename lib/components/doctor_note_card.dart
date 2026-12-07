import 'package:flutter/material.dart';

import 'package:verdasense/components/app_card.dart';
import 'package:verdasense/components/formatters.dart';
import 'package:verdasense/components/icon_tile.dart';
import 'package:verdasense/components/review_chip.dart';
import 'package:verdasense/components/status_chip.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// A note from the patient's clinic (component_inventory.md C31).
///
/// Shown on the check view (Latest: that check's note) and Progress (the
/// wound's newest check with a note), Stage 8. There is no "no note yet"
/// state (decision AM): screens show no card without a note.
class DoctorNoteCard extends StatefulWidget {
  const DoctorNoteCard({super.key, required this.noteText, this.doctorName, this.notedAt});

  final String noteText;

  /// Display name; shown with the "Dr." prefix (formatDoctorName).
  final String? doctorName;
  final DateTime? notedAt;

  static const String title = 'From your clinic';
  static const int collapsedLines = 6;

  /// "Dr. Lee · 7 Oct 2026", the date alone without a name, null without both.
  static String? bylineFor(String? doctorName, DateTime? notedAt) {
    final name = formatDoctorName(doctorName);
    final date = notedAt == null ? null : formatDate(notedAt);
    if (name == null && date == null) return null;
    return [?name, ?date].join(' · ');
  }

  @override
  State<DoctorNoteCard> createState() => _DoctorNoteCardState();
}

class _DoctorNoteCardState extends State<DoctorNoteCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final byline = DoctorNoteCard.bylineFor(widget.doctorName, widget.notedAt);
    final bodyStyle = AppTypography.bodyMd.copyWith(color: AppColors.textBody);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The chip sits under the title, so the header fits at large text.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconTile(icon: Icons.medical_services_outlined),
              const SizedBox(width: AppSpacing.smd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        DoctorNoteCard.title,
                        style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const ReviewChip(status: ReviewStatus.reviewed, size: ChipSize.sm),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smd),
          LayoutBuilder(
            builder: (context, constraints) {
              // Only offer "Show more" when the note really is longer.
              final painter = TextPainter(
                text: TextSpan(text: widget.noteText, style: bodyStyle),
                maxLines: DoctorNoteCard.collapsedLines,
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              )..layout(maxWidth: constraints.maxWidth);
              final long = painter.didExceedMaxLines;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.noteText,
                    style: bodyStyle,
                    maxLines: _expanded || !long ? null : DoctorNoteCard.collapsedLines,
                    overflow: _expanded || !long ? null : TextOverflow.ellipsis,
                  ),
                  if (long)
                    TextButton(
                      onPressed: () => setState(() => _expanded = !_expanded),
                      child: Text(_expanded ? 'Show less' : 'Show more'),
                    ),
                ],
              );
            },
          ),
          if (byline != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(byline, style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
          ],
        ],
      ),
    );
  }
}
