/// Home greeting text (component_inventory.md §6 R2, decision AI).
///
/// Pure Dart; the screen passes the device clock, so every boundary can be
/// unit-tested.
library;

/// "Good morning" (05:00–11:59), "Good afternoon" (12:00–17:59) or
/// "Good evening" (otherwise), by [now]'s local hour.
String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour >= 5 && hour < 12) return 'Good morning';
  if (hour >= 12 && hour < 18) return 'Good afternoon';
  return 'Good evening';
}

/// The greeting followed by ", " and the name, or just the greeting when there's no name.
String greetingWithName(String greeting, String? name) {
  final n = name?.trim();
  return n == null || n.isEmpty ? greeting : '$greeting, $n';
}
