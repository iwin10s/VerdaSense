/// The chosen slot was taken by someone else (code 'slot_taken', decision
/// AP). Nothing was booked or moved; the original appointment is unchanged.
class SlotTakenException implements Exception {
  const SlotTakenException();

  @override
  String toString() => 'SlotTakenException';
}

/// Any other failure from the appointment edge functions. [message] is the
/// server's text, for logs only: screens show their own readable copy.
class AppointmentRequestException implements Exception {
  const AppointmentRequestException(this.message, {this.status});

  final String message;
  final int? status;

  @override
  String toString() => 'AppointmentRequestException($status): $message';
}
