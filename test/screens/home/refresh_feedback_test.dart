import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';

void main() {
  test('waits for busy, then done', () async {
    final states = StreamController<String>.broadcast();
    var finished = false;
    final done = waitForReload<String>(states.stream,
            isBusy: (s) => s == 'loading', isDone: (s) => s == 'success' || s == 'failure')
        .then((_) => finished = true);
    states.add('success'); // an old state before the reload started
    await Future<void>.delayed(Duration.zero);
    expect(finished, isFalse);
    states.add('loading');
    await Future<void>.delayed(Duration.zero);
    expect(finished, isFalse);
    states.add('failure');
    await done;
    expect(finished, isTrue);
    await states.close();
  });

  test('gives up after the timeout without throwing', () async {
    final states = StreamController<String>.broadcast();
    await waitForReload<String>(states.stream,
        isBusy: (s) => s == 'loading',
        isDone: (s) => s == 'success',
        timeout: const Duration(milliseconds: 10));
    await states.close();
  });
}
