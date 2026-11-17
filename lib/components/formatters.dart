import 'package:intl/intl.dart';

/// Shared display formatters (decision 24). Pure functions, no state.
///
/// Rules (CLAUDE.md, component_inventory.md §3):
/// - "—" is ONLY for missing numbers (area, delta, percent).
/// - Missing names / dates / text are not formatted at all; the caller hides
///   that line. [formatDoctorName] returns null for that reason.
/// - Negative numbers use the true minus sign U+2212, not a hyphen.
/// - Dates and times are shown in the device's local time.

/// U+2212 MINUS SIGN.
const String kMinusSign = '−';

/// Placeholder for a missing number.
const String kMissingNumber = '—';

const String _locale = 'en_US';

final DateFormat _date = DateFormat('d MMM yyyy', _locale);
final DateFormat _time = DateFormat('h:mm a', _locale);
final NumberFormat _oneDecimal = NumberFormat('#,##0.0', _locale);
final NumberFormat _whole = NumberFormat('#,##0', _locale);

/// "14 Oct 2026"
String formatDate(DateTime value) => _noBreak(_date.format(value.toLocal()));

final DateFormat _dayMonth = DateFormat('d MMM', _locale);
final DateFormat _weekday = DateFormat('EEEE', _locale);
final DateFormat _monthAbbr = DateFormat('MMM', _locale);
final DateFormat _weekdayDate = DateFormat('EEE, d MMM yyyy', _locale);

/// "Thursday" (appointment screen-reader labels).
String formatWeekday(DateTime value) => _weekday.format(value.toLocal());

final DateFormat _weekdayShort = DateFormat('EEE', _locale);

/// "Thu" (appointment list cards, next to the date badge).
String formatWeekdayShort(DateTime value) => _weekdayShort.format(value.toLocal());

/// "Oct" (appointment date badge).
String formatMonthAbbr(DateTime value) => _monthAbbr.format(value.toLocal());

/// "Thu, 23 Oct 2026" (appointment summaries).
String formatWeekdayDate(DateTime value) => _noBreak(_weekdayDate.format(value.toLocal()));

final DateFormat _monthYear = DateFormat('MMMM yyyy', _locale);

/// "October 2026" (calendar month header).
String formatMonthYear(DateTime value) => _monthYear.format(value.toLocal());

/// "16 Sep" (chart axes and summaries).
String formatDayMonth(DateTime value) => _noBreak(_dayMonth.format(value.toLocal()));

/// "7 Oct" in [now]'s year, otherwise "7 Oct 2025" (change chips, decision
/// AN). [now] defaults to the device clock.
String formatDateCompact(DateTime value, {DateTime? now}) {
  final year = (now ?? DateTime.now()).toLocal().year;
  return value.toLocal().year == year ? formatDayMonth(value) : formatDate(value);
}

/// Whole-number percentages that sum to exactly 100, by largest remainder
/// (decision AO): each value is floored, then the leftover points go to the
/// largest fractional parts (ties: earlier first). Negative or NaN values
/// count as 0; an all-zero input stays all zero.
List<int> roundPercentsTo100(List<double> values) {
  final clean = [for (final v in values) (v.isNaN || v < 0) ? 0.0 : v];
  final total = clean.fold<double>(0, (a, b) => a + b);
  if (total <= 0) return List.filled(clean.length, 0);
  final scaled = [for (final v in clean) v / total * 100];
  final floors = [for (final v in scaled) v.floor()];
  var left = 100 - floors.fold<int>(0, (a, b) => a + b);
  final order = List.generate(scaled.length, (i) => i)
    ..sort((a, b) {
      final byFraction = (scaled[b] - floors[b]).compareTo(scaled[a] - floors[a]);
      return byFraction != 0 ? byFraction : a.compareTo(b);
    });
  for (final i in order) {
    if (left <= 0) break;
    floors[i]++;
    left--;
  }
  return floors;
}

/// No-break spaces inside a date or time, so "15 Nov 2026" and "10:30 AM"
/// never wrap in the middle. Every date display goes through these
/// formatters.
String _noBreak(String text) => text.replaceAll(' ', '\u00A0');

/// "10:30 AM"
String formatTime(DateTime value) => _noBreak(_time.format(value.toLocal()));

/// "14 Oct 2026, 10:30 AM"
String formatDateTime(DateTime value) =>
    '${formatDate(value)}, ${formatTime(value)}';

/// Wound area.
/// - calibrated (scale set): "18.4 cm²", one decimal
/// - uncalibrated: "1,240 px²", whole pixels
/// - null: "—"
/// - [approximate] (box area, decision R): "approx. 18.4 cm²"
String formatArea(double? value, {required bool calibrated, bool approximate = false}) {
  if (value == null || value.isNaN) return kMissingNumber;
  final text = calibrated
      ? '${_oneDecimal.format(_round(value, 1))} cm²'
      : '${_whole.format(_round(value, 0))} px²';
  return approximate ? '$kApproxPrefix $text' : text;
}

/// Prefix for box-based areas (decision R / AL): "approx. 18.4 cm²".
const String kApproxPrefix = 'approx.';

/// What screen readers hear for a formatted area: "approx." is read as
/// "approximately".
String spokenArea(String formatted) =>
    formatted.startsWith(kApproxPrefix)
        ? 'approximately${formatted.substring(kApproxPrefix.length)}'
        : formatted;

/// Signed area change: "−2.1 cm²" / "+1.3 cm²" / "0.0 cm²"; null → "—".
/// A change that rounds to zero is shown unsigned.
String formatSignedArea(double? delta, {required bool calibrated}) {
  if (delta == null || delta.isNaN) return kMissingNumber;
  final unit = calibrated ? 'cm²' : 'px²';
  final format = calibrated ? _oneDecimal : _whole;
  final rounded = _round(delta, calibrated ? 1 : 0);
  final magnitude = format.format(rounded.abs());
  return '${_sign(rounded)}$magnitude $unit';
}

/// Percentage with one decimal by default.
/// - signed (default): "−29.2%" / "+4.0%" / "0.0%"
/// - unsigned (e.g. tissue share): "62.0%", or "62%" with decimals: 0
/// - null → "—"
String formatPercent(double? value, {bool signed = true, int decimals = 1}) {
  if (value == null || value.isNaN) return kMissingNumber;
  final rounded = _round(value, decimals);
  final magnitude = rounded.abs().toStringAsFixed(decimals);
  if (!signed) return '${rounded < 0 ? kMinusSign : ''}$magnitude%';
  return '${_sign(rounded)}$magnitude%';
}

/// "Dr. " + the display name exactly as stored. Never derives a surname
/// (Chinese names put the family name first; Malay names have no surname).
/// Returns null when there is no name, so the caller hides the name line.
/// A name that already starts with "Dr" is returned unchanged.
String? formatDoctorName(String? displayName) {
  final name = displayName?.trim();
  if (name == null || name.isEmpty) return null;
  if (RegExp(r'^dr\.?\s', caseSensitive: false).hasMatch(name)) return name;
  return 'Dr. $name';
}

/// Words skipped when picking initials (Malay and Indian naming connectors),
/// compared case-insensitively.
const Set<String> _nameConnectors = {'bin', 'binti', 'bt', 'a/l', 'a/p'};

/// Up to two initials for an avatar: the first letter of the first two words
/// of [name], uppercased, skipping connector words (decision AG):
/// "Wing Teng" → "WT", "Tan Mei Ling" → "TM", "Muhammad bin Ali" → "MA",
/// "Rajesh a/l Kumar" → "RK". One word → one letter. Returns null when there
/// is no name (the avatar then shows a person icon). Picks letters only; it
/// never derives a surname.
String? initialsOf(String? name) {
  if (name == null) return null;
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !_nameConnectors.contains(w.toLowerCase()))
      .toList();
  if (words.isEmpty) return null;
  return words.take(2).map((w) => String.fromCharCode(w.runes.first).toUpperCase()).join();
}

String _sign(double rounded) {
  if (rounded < 0) return kMinusSign;
  if (rounded > 0) return '+';
  return '';
}

/// Rounds half away from zero at [decimals] places. All formatters use this
/// so the same value always displays the same way (NumberFormat alone uses
/// the binary value, e.g. 18.45 → "18.4").
double _round(double value, int decimals) {
  final factor = _pow10(decimals);
  return (value * factor).roundToDouble() / factor;
}

double _pow10(int n) {
  var result = 1.0;
  for (var i = 0; i < n; i++) {
    result *= 10;
  }
  return result;
}
