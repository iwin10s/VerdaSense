/// Pure validation helpers shared by the auth screens (component_inventory.md
/// §6 Auth). No Flutter imports; unit-tested in
/// test/screens/auth/auth_validation_test.dart.
library;

/// Which of the three password rules a value meets. The rules are the ones
/// the app already used (8+ characters; upper and lowercase; a number and a
/// symbol from the same symbol set).
class PasswordRules {
  const PasswordRules({
    required this.length,
    required this.upperLower,
    required this.numberSymbol,
  });

  final bool length;
  final bool upperLower;
  final bool numberSymbol;

  bool get allMet => length && upperLower && numberSymbol;
}

final RegExp _upper = RegExp(r'[A-Z]');
final RegExp _lower = RegExp(r'[a-z]');
final RegExp _digit = RegExp(r'[0-9]');
final RegExp _symbol = RegExp(r'[!@#\$&*~`)\%\-(_+=;:,.<>/?"[{\]}\|^]');

PasswordRules passwordRules(String value) => PasswordRules(
  length: value.length >= 8,
  upperLower: _upper.hasMatch(value) && _lower.hasMatch(value),
  numberSymbol: _digit.hasMatch(value) && _symbol.hasMatch(value),
);

/// The sign-in email pattern, now also used by Create account and the reset
/// sheet. (Ends in {2,4}: long top-level domains are rejected; see backlog.)
final RegExp _email = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');

bool isValidEmail(String value) => _email.hasMatch(value);
