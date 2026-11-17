import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/formatters.dart';

void main() {
  const minus = '−';

  group('formatDate', () {
    test('day month year, no leading zero', () {
      expect(formatDate(DateTime(2026, 10, 14)), '14\u00A0Oct\u00A02026');
      expect(formatDate(DateTime(2026, 9, 7)), '7\u00A0Sep\u00A02026');
    });

    test('across month and year boundaries', () {
      expect(formatDate(DateTime(2026, 12, 31)), '31\u00A0Dec\u00A02026');
      expect(formatDate(DateTime(2027, 1, 1)), '1\u00A0Jan\u00A02027');
    });
  });

  group('formatTime', () {
    test('12-hour clock with AM/PM', () {
      expect(formatTime(DateTime(2026, 10, 14, 10, 30)), '10:30\u00A0AM');
      expect(formatTime(DateTime(2026, 10, 14, 14, 5)), '2:05\u00A0PM');
    });

    test('midnight and noon', () {
      expect(formatTime(DateTime(2026, 10, 14, 0, 0)), '12:00\u00A0AM');
      expect(formatTime(DateTime(2026, 10, 14, 12, 0)), '12:00\u00A0PM');
    });

    test('single-digit hour has no leading zero', () {
      expect(formatTime(DateTime(2026, 10, 14, 9, 0)), '9:00\u00A0AM');
    });
  });

  test('formatDateTime joins date and time', () {
    expect(formatDateTime(DateTime(2026, 10, 14, 10, 30)), '14\u00A0Oct\u00A02026, 10:30\u00A0AM');
  });

  test('UTC input is shown in local time', () {
    final utc = DateTime.utc(2026, 10, 14, 2, 30);
    expect(formatDateTime(utc), formatDateTime(utc.toLocal()));
  });

  group('formatArea', () {
    test('calibrated: one decimal, cm²', () {
      expect(formatArea(18.4, calibrated: true), '18.4 cm²');
      expect(formatArea(18.45, calibrated: true), '18.5 cm²');
      expect(formatArea(3, calibrated: true), '3.0 cm²');
      expect(formatArea(1234.5, calibrated: true), '1,234.5 cm²');
    });

    test('uncalibrated: whole pixels with thousands separator, px²', () {
      expect(formatArea(1240, calibrated: false), '1,240 px²');
      expect(formatArea(1239.6, calibrated: false), '1,240 px²');
    });

    test('missing number is an em dash', () {
      expect(formatArea(null, calibrated: true), '—');
      expect(formatArea(double.nan, calibrated: false), '—');
    });
  });

  group('formatSignedArea', () {
    test('negative uses U+2212, not a hyphen', () {
      final text = formatSignedArea(-2.1, calibrated: true);
      expect(text, '${minus}2.1 cm²');
      expect(text.contains('-'), isFalse);
      expect(text.codeUnitAt(0), 0x2212);
    });

    test('positive has a plus sign', () {
      expect(formatSignedArea(1.3, calibrated: true), '+1.3 cm²');
    });

    test('zero, or rounding to zero, is unsigned', () {
      expect(formatSignedArea(0, calibrated: true), '0.0 cm²');
      expect(formatSignedArea(-0.04, calibrated: true), '0.0 cm²');
      expect(formatSignedArea(0.04, calibrated: true), '0.0 cm²');
    });

    test('halves round away from zero, for negatives too', () {
      expect(formatSignedArea(-2.15, calibrated: true), '${minus}2.2 cm²');
      expect(formatSignedArea(2.15, calibrated: true), '+2.2 cm²');
      expect(formatSignedArea(-0.05, calibrated: true), '${minus}0.1 cm²');
      expect(formatSignedArea(-1.25, calibrated: true), '${minus}1.3 cm²');
      expect(formatSignedArea(-150.5, calibrated: false), '${minus}151 px²');
    });

    test('uncalibrated delta in px²', () {
      expect(formatSignedArea(-150.4, calibrated: false), '${minus}150 px²');
      expect(formatSignedArea(2500, calibrated: false), '+2,500 px²');
    });

    test('missing', () {
      expect(formatSignedArea(null, calibrated: true), '—');
    });
  });

  group('formatPercent', () {
    test('signed by default, U+2212 for negative', () {
      expect(formatPercent(-29.2), '${minus}29.2%');
      expect(formatPercent(-29.2).contains('-'), isFalse);
      expect(formatPercent(4), '+4.0%');
    });

    test('halves round away from zero, for negatives too', () {
      expect(formatPercent(-29.25), '${minus}29.3%');
      expect(formatPercent(29.25), '+29.3%');
      expect(formatPercent(-0.05), '${minus}0.1%');
    });

    test('zero is unsigned', () {
      expect(formatPercent(0), '0.0%');
      expect(formatPercent(-0.04), '0.0%');
    });

    test('unsigned share and decimals', () {
      expect(formatPercent(62, signed: false), '62.0%');
      expect(formatPercent(62.4, signed: false, decimals: 0), '62%');
      expect(formatPercent(78.25, decimals: 0), '+78%');
    });

    test('missing', () {
      expect(formatPercent(null), '—');
    });
  });

  group('formatDoctorName', () {
    test('prefixes Dr. to the display name exactly as given', () {
      expect(formatDoctorName('Lee'), 'Dr. Lee');
    });

    test('Chinese name order is kept (family name first, no surname guess)', () {
      expect(formatDoctorName('Tan Mei Ling'), 'Dr. Tan Mei Ling');
    });

    test('Malay name without a surname is kept whole', () {
      expect(formatDoctorName('Nurul Aina binti Ahmad'), 'Dr. Nurul Aina binti Ahmad');
    });

    test('trims whitespace', () {
      expect(formatDoctorName('  Siti Aminah  '), 'Dr. Siti Aminah');
    });

    test('does not double the prefix', () {
      expect(formatDoctorName('Dr. Lim Wei'), 'Dr. Lim Wei');
      expect(formatDoctorName('dr Lim Wei'), 'dr Lim Wei');
    });

    test('names starting with "Dr" letters are still prefixed', () {
      expect(formatDoctorName('Drusilla Ong'), 'Dr. Drusilla Ong');
    });

    test('null or empty returns null (caller hides the line), never a dash', () {
      expect(formatDoctorName(null), isNull);
      expect(formatDoctorName(''), isNull);
      expect(formatDoctorName('   '), isNull);
    });
  });

  group('initialsOf', () {
    test('first letter of the first two words', () {
      expect(initialsOf('Wing Teng'), 'WT');
      expect(initialsOf('Tan Mei Ling'), 'TM');
      expect(initialsOf('nurul aina'), 'NA');
    });

    test('skips Malay and Indian connector words, case-insensitively', () {
      expect(initialsOf('Muhammad bin Ali'), 'MA');
      expect(initialsOf('Siti binti Abdullah'), 'SA');
      expect(initialsOf('Aminah bt Hassan'), 'AH');
      expect(initialsOf('Rajesh a/l Kumar'), 'RK');
      expect(initialsOf('Priya A/P Raman'), 'PR');
      expect(initialsOf('Ahmad BIN Yusof'), 'AY');
    });

    test('one word, extra spaces, no name', () {
      expect(initialsOf('Pat'), 'P');
      expect(initialsOf('  Wing   Teng  '), 'WT');
      expect(initialsOf(''), isNull);
      expect(initialsOf('   '), isNull);
      expect(initialsOf(null), isNull);
      expect(initialsOf('bin'), isNull, reason: 'only a connector');
    });
  });

  group('no-break dates and times (simulator review)', () {
    final at = DateTime(2026, 11, 15, 10, 30);
    test('dates and times never contain an ordinary space', () {
      for (final text in [formatDate(at), formatDayMonth(at), formatTime(at), formatDateTime(at).split(', ').first]) {
        expect(text.contains(' '), isFalse, reason: '"$text"');
      }
      expect(formatDate(at), '15\u00A0Nov\u00A02026');
      expect(formatTime(at), '10:30\u00A0AM');
      expect(formatDateTime(at), '15\u00A0Nov\u00A02026, 10:30\u00A0AM',
          reason: 'only the comma space can break');
    });
  });

  test('formatDateCompact: year omitted only in the current year', () {
    final now = DateTime(2026, 11, 15);
    expect(formatDateCompact(DateTime(2026, 10, 7), now: now), '7\u00A0Oct');
    expect(formatDateCompact(DateTime(2025, 10, 7), now: now), '7\u00A0Oct\u00A02025');
  });

  group('roundPercentsTo100 (decision AO)', () {
    int sum(List<int> v) => v.fold(0, (a, b) => a + b);
    test('always sums to 100 by largest remainder', () {
      expect(roundPercentsTo100([71.6, 23.1, 5.3]), [72, 23, 5]);
      expect(roundPercentsTo100([33.3, 33.3, 33.4]), [33, 33, 34]);
      expect(roundPercentsTo100([33.33, 33.33, 33.33]), [34, 33, 33], reason: 'tie: earlier first');
      expect(roundPercentsTo100([66.7, 33.4, 0]), [67, 33, 0], reason: 'input sums to 100.1');
      for (final v in [[50.05, 49.95, 0.0], [99.9, 0.1, 0.0], [12.5, 12.5, 75.0]]) {
        expect(sum(roundPercentsTo100(v)), 100, reason: '$v');
      }
    });
    test('0, negative, NaN and all-zero input', () {
      expect(roundPercentsTo100([100, 0, 0]), [100, 0, 0]);
      expect(roundPercentsTo100([0, 0, 0]), [0, 0, 0]);
      expect(sum(roundPercentsTo100([double.nan, -5, 40])), 100);
    });
  });

  test('appointment formatters: weekday, month abbr, weekday date', () {
    final d = DateTime(2026, 10, 23, 10, 30);
    expect(formatWeekday(d), 'Friday');
    expect(formatWeekdayShort(d), 'Fri');
    expect(formatMonthAbbr(d), 'Oct');
    expect(formatWeekdayDate(d), 'Fri,\u00A023\u00A0Oct\u00A02026', reason: 'no-break spaces throughout');
    expect(formatMonthYear(d), 'October 2026');
  });
}
