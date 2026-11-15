/// Pull-to-refresh helpers shared by Home and Wounds (decision AJ).
///
/// Lives next to wound_sites.dart, the other Home/Wounds helper (backlog:
/// move both to a shared folder during Cleanup).
library;

import 'dart:async';

/// SnackBar text when a refresh fails while a list is already showing; the
/// list stays on screen.
const String kRefreshFailedMessage = "Couldn't refresh. Showing your last loaded wounds.";

/// How long pull to refresh waits before giving up and hiding the spinner.
const Duration kRefreshTimeout = Duration(seconds: 15);

/// Completes once [states] has gone busy and then reached a finished state
/// ([isDone]: loaded or failed), or after [timeout]. Never throws.
///
/// Call it **before** adding the refresh event, so no state is missed:
/// `final done = waitForReload(...); bloc.add(event); await done;`
Future<void> waitForReload<S>(
  Stream<S> states, {
  required bool Function(S state) isBusy,
  required bool Function(S state) isDone,
  Duration timeout = kRefreshTimeout,
}) async {
  try {
    await states.skipWhile((s) => !isBusy(s)).firstWhere(isDone).timeout(timeout);
  } catch (_) {
    // Timed out or the bloc closed: just stop the spinner.
  }
}
