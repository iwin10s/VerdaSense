import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Inline month calendar for the Book screen (Stitch "Book appointment",
/// decision AR). Plain Flutter rather than `table_calendar`, whose cells
/// can't announce "unavailable" or "selected" to screen readers.
///
/// - Days before [firstDay] or after [lastDay] are disabled ("unavailable").
/// - Rows are at least 48pt tall and the whole cell is the tap target; the
///   width is a seventh of the card (about 44pt on an iPhone SE, a deliberate
///   exception recorded in AR).
/// - Day numbers scale at most 1.5×, so they never clip in the cells.
///
/// Owns only the shown month (ephemeral UI state).
class CalendarMonthGrid extends StatefulWidget {
  const CalendarMonthGrid({
    super.key,
    required this.firstDay,
    required this.lastDay,
    this.selectedDay,
    this.initialMonth,
    required this.onDaySelected,
  });

  /// Plain dates (only year, month and day are used).
  final DateTime firstDay;
  final DateTime lastDay;
  final DateTime? selectedDay;

  /// The month shown first; defaults to [selectedDay], else [firstDay].
  final DateTime? initialMonth;
  final ValueChanged<DateTime> onDaySelected;

  static const String previousMonthLabel = 'Previous month';
  static const String nextMonthLabel = 'Next month';
  static const String unavailableSuffix = 'unavailable';
  static const String todaySuffix = 'today';
  static const List<String> weekdayLabels = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
  static const List<String> weekdayNames = [
    'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  ];

  /// Row height (the 48pt touch target).
  static const double rowHeight = AppSpacing.minTouchTarget;

  /// Largest text scale for day numbers and weekday labels.
  static const double maxTextScale = 1.5;

  @override
  State<CalendarMonthGrid> createState() => _CalendarMonthGridState();
}

class _CalendarMonthGridState extends State<CalendarMonthGrid> {
  late DateTime _month;

  static DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);
  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    var start = _monthOf(widget.initialMonth ?? widget.selectedDay ?? widget.firstDay);
    if (start.isBefore(_monthOf(widget.firstDay))) start = _monthOf(widget.firstDay);
    if (start.isAfter(_monthOf(widget.lastDay))) start = _monthOf(widget.lastDay);
    _month = start;
  }

  bool get _canGoBack => _month.isAfter(_monthOf(widget.firstDay));
  bool get _canGoForward => _month.isBefore(_monthOf(widget.lastDay));

  void _shift(int months) => setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CalendarMonthGrid.maxTextScale,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          const SizedBox(height: AppSpacing.sm),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final label in CalendarMonthGrid.weekdayLabels)
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final week in _weeks()) Row(children: [for (final day in week) Expanded(child: _cell(day))]),
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        IconButton(
          tooltip: CalendarMonthGrid.previousMonthLabel,
          onPressed: _canGoBack ? () => _shift(-1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              formatMonthYear(_month),
              textAlign: TextAlign.center,
              style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
            ),
          ),
        ),
        IconButton(
          tooltip: CalendarMonthGrid.nextMonthLabel,
          onPressed: _canGoForward ? () => _shift(1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  /// The shown month as weeks of 7 (Sunday first); null = blank cell.
  List<List<DateTime?>> _weeks() {
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = _month.weekday % 7; // Sunday = 0
    final cells = <DateTime?>[
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= daysInMonth; d++) DateTime(_month.year, _month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
  }

  Widget _cell(DateTime? day) {
    if (day == null) return const SizedBox(height: CalendarMonthGrid.rowHeight);
    final enabled = !day.isBefore(_dayOf(widget.firstDay)) && !day.isAfter(_dayOf(widget.lastDay));
    final selected = widget.selectedDay != null && DateUtils.isSameDay(day, widget.selectedDay);
    final today = DateUtils.isSameDay(day, widget.firstDay);

    final label = [
      '${CalendarMonthGrid.weekdayNames[day.weekday % 7]}, ${formatDate(day)}',
      if (today) CalendarMonthGrid.todaySuffix,
      if (!enabled) CalendarMonthGrid.unavailableSuffix,
    ].join(', ');

    final Color text = selected
        ? AppColors.onPrimary
        : (enabled ? (today ? AppColors.primary : AppColors.textBody) : AppColors.textDisabled);

    return Semantics(
      label: label,
      button: enabled,
      enabled: enabled,
      selected: selected,
      // Own tap action: excludeSemantics drops the InkWell's.
      onTap: enabled ? () => widget.onDaySelected(day) : null,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('calendar-day-${day.year}-${day.month}-${day.day}'),
        onTap: enabled ? () => widget.onDaySelected(day) : null,
        customBorder: const CircleBorder(),
        child: SizedBox(
          height: CalendarMonthGrid.rowHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = (constraints.maxWidth < constraints.maxHeight ? constraints.maxWidth : constraints.maxHeight) -
                  AppSpacing.xs;
              return Center(
                child: Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? AppColors.primary : null,
                    // Today: a ring as well as the colour.
                    border: today && !selected ? Border.all(color: AppColors.primary, width: 1.5) : null,
                  ),
                  child: Text(
                    '${day.day}',
                    style: (selected || today ? AppTypography.labelMd : AppTypography.bodyMd).copyWith(
                      color: text,
                      fontSize: AppTypography.bodyMd.fontSize,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
