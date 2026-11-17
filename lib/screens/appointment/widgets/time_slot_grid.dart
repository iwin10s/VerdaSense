import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// What the time grid shows.
enum TimeSlotGridState { noDate, loading, loaded, error }

/// One free time: [value] is sent to the server ("HH:MM", clinic time),
/// [label] is shown (phone local time, e.g. "10:00 AM").
class TimeSlotOption {
  const TimeSlotOption({required this.value, required this.label});

  final String value;
  final String label;
}

/// Free times for the chosen day (Stitch "Book appointment", decision AR):
/// only free slots, as [SelectChip]s, with no-date / loading / empty /
/// error states.
class TimeSlotGrid extends StatelessWidget {
  const TimeSlotGrid({
    super.key,
    required this.state,
    this.slots = const [],
    this.selected,
    required this.onSelected,
    this.onRetry,
  });

  final TimeSlotGridState state;
  final List<TimeSlotOption> slots;

  /// The selected [TimeSlotOption.value].
  final String? selected;
  final ValueChanged<String> onSelected;
  final VoidCallback? onRetry;

  static const String noDateMessage = 'Choose a date to see free times.';
  static const String loadingTitle = 'Checking free times…';
  static const String emptyTitle = 'No free times on this day';
  static const String emptyMessage = 'Try another date.';
  static const String errorTitle = "Couldn't load free times";
  static const String errorMessage = 'Check your connection and try again.';
  static const String retryLabel = 'Try again';

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case TimeSlotGridState.noDate:
        return const StateView(kind: StateViewKind.empty, icon: Icons.event_outlined, title: noDateMessage);
      case TimeSlotGridState.loading:
        return const StateView(kind: StateViewKind.loading, title: loadingTitle);
      case TimeSlotGridState.error:
        return StateView(
          kind: StateViewKind.error,
          title: errorTitle,
          message: errorMessage,
          actionLabel: onRetry == null ? null : retryLabel,
          onAction: onRetry,
        );
      case TimeSlotGridState.loaded:
        if (slots.isEmpty) {
          return const StateView(
            kind: StateViewKind.empty,
            icon: Icons.event_busy_outlined,
            title: emptyTitle,
            message: emptyMessage,
          );
        }
        return LayoutBuilder(builder: (context, constraints) {
          // 3 columns as in Stitch; fewer when large text makes chips wide.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final columns = scale >= 1.6 ? (constraints.maxWidth < 360 ? 1 : 2) : 3;
          final width = (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final slot in slots)
                SizedBox(
                  width: width,
                  child: SelectChip(
                    key: ValueKey('slot-${slot.value}'),
                    label: slot.label,
                    selected: slot.value == selected,
                    onTap: () => onSelected(slot.value),
                  ),
                ),
            ],
          );
        });
    }
  }
}
