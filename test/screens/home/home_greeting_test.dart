import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/home/home_greeting.dart';

void main() {
  DateTime at(int h, int m) => DateTime(2026, 11, 15, h, m);

  test('time-of-day boundaries', () {
    expect(greetingFor(at(4, 59)), 'Good evening');
    expect(greetingFor(at(5, 0)), 'Good morning');
    expect(greetingFor(at(11, 59)), 'Good morning');
    expect(greetingFor(at(12, 0)), 'Good afternoon');
    expect(greetingFor(at(17, 59)), 'Good afternoon');
    expect(greetingFor(at(18, 0)), 'Good evening');
    expect(greetingFor(at(23, 59)), 'Good evening');
    expect(greetingFor(at(0, 0)), 'Good evening');
  });

  test('with and without a name', () {
    expect(greetingWithName('Good morning', 'Wing Teng'), 'Good morning, Wing Teng');
    expect(greetingWithName('Welcome', '  Pat  '), 'Welcome, Pat');
    expect(greetingWithName('Good morning', null), 'Good morning');
    expect(greetingWithName('Good morning', '   '), 'Good morning');
  });
}
