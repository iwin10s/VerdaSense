import 'package:intl/intl.dart';

/// Date of birth as stored in `users.date_of_birth` (a Postgres `date`):
/// always written as `yyyy-MM-dd`, or null when not set — an empty string
/// is rejected by the database (decision AT).
///
/// Older rows and the old edit dialog used other formats; they're read here
/// so the next save writes them back as ISO.
final List<DateFormat> _readFormats = [
  DateFormat('yyyy-MM-dd', 'en_US'),
  DateFormat('dd MMM yyyy', 'en_US'),
  DateFormat('MMM dd, yyyy', 'en_US'),
];

/// The date in [value], or null when it's empty or unreadable.
DateTime? parseDateOfBirth(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  for (final format in _readFormats) {
    try {
      final d = format.parseStrict(text);
      return DateTime(d.year, d.month, d.day);
    } on FormatException {
      continue;
    }
  }
  return null;
}

/// The storage form: `yyyy-MM-dd`, or null when [date] is null.
String? storeDateOfBirth(DateTime? date) =>
    date == null ? null : DateFormat('yyyy-MM-dd', 'en_US').format(date);
