import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/auth/auth_validation.dart';

// The regex the screens used before the rebuild (sign-up / reset validator).
final _legacyStrong = RegExp(
  r'^(?=.*?[A-Z])(?=.*?[a-z])(?=.*?[0-9])(?=.*?[!@#\$&*~`)\%\-(_+=;:,.<>/?"[{\]}\|^]).{8,}$',
);

void main() {
  group('passwordRules', () {
    test('each rule on its own', () {
      expect(passwordRules('abcdefgh').length, isTrue);
      expect(passwordRules('abcdefg').length, isFalse);
      expect(passwordRules('Ab').upperLower, isTrue);
      expect(passwordRules('ab').upperLower, isFalse);
      expect(passwordRules('AB').upperLower, isFalse);
      expect(passwordRules('1!').numberSymbol, isTrue);
      expect(passwordRules('11').numberSymbol, isFalse);
      expect(passwordRules('!!').numberSymbol, isFalse);
    });

    test('allMet only when all three are met', () {
      expect(passwordRules('CareRecovery2026!').allMet, isTrue);
      expect(passwordRules('carerecovery2026!').allMet, isFalse);
      expect(passwordRules('CareRecovery!').allMet, isFalse);
      expect(passwordRules('Ab1!').allMet, isFalse);
      expect(passwordRules('').allMet, isFalse);
    });

    test('agrees with the previous validator regex', () {
      const samples = [
        'CareRecovery2026!', 'Abcdefg1!', 'abcdefg1!', 'ABCDEFG1!', 'Abcdefgh!', 'Abcdefgh1',
        'Ab1!', 'Passw0rd\$', 'Passw0rd^', 'Passw0rd|', 'Passw0rd"', 'Passw0rd ', 'Passw0rd£',
        'Pässw0rd!', '', '        ', 'Aa1!Aa1!',
      ];
      for (final s in samples) {
        expect(passwordRules(s).allMet, _legacyStrong.hasMatch(s), reason: s);
      }
    });
  });

  group('isValidEmail', () {
    test('accepts ordinary addresses', () {
      expect(isValidEmail('name@example.com'), isTrue);
      expect(isValidEmail('first.last@clinic.com.my'), isTrue);
      expect(isValidEmail('a-b_c@x-y.org'), isTrue);
    });

    test('rejects malformed ones', () {
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('abc'), isFalse);
      expect(isValidEmail('a@b'), isFalse);
      expect(isValidEmail('a @b.com'), isFalse);
      expect(isValidEmail('@example.com'), isFalse);
    });

    test('documents the {2,4} TLD limit (backlog)', () {
      expect(isValidEmail('a@clinic.health'), isFalse);
    });
  });
}
