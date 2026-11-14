// CLAUDE.md: components import only lib/theme/ and lib/components/, plus
// flutter, fl_chart, cached_network_image and intl. This keeps them free of
// BLoCs, repositories, entities, lib/measurement/ and screen-level types
// such as the shell's AppTab enum.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _allowed = <RegExp>[
  RegExp(r'^dart:'),
  RegExp(r'^package:flutter/'),
  RegExp(r'^package:fl_chart/'),
  RegExp(r'^package:cached_network_image/'),
  RegExp(r'^package:intl/'),
  RegExp(r'^package:verdasense/theme/'),
  RegExp(r'^package:verdasense/components/'),
  RegExp(r'^[a-z_]+\.dart$'), // same-folder relative import
];

void main() {
  test('lib/components imports only allowed libraries', () {
    final files = Directory('lib/components')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);

    final directive = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true);
    final violations = <String>[];
    for (final file in files) {
      for (final m in directive.allMatches(file.readAsStringSync())) {
        final uri = m.group(1)!;
        if (!_allowed.any((r) => r.hasMatch(uri))) violations.add('${file.path}: $uri');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
