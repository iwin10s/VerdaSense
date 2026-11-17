import 'package:appointment_repository/appointment_repository.dart';
import 'package:equatable/equatable.dart';

/// Loading the free times for the chosen day.
enum SlotsStatus { idle, loading, loaded, failure }

/// Sending the booking / the new time.
enum BookingSubmit { idle, submitting, booked, rescheduled, failed }

/// Why a submit failed; the screen shows its own copy (never raw text).
enum BookingFailure {
  /// Someone else just took the time; nothing was booked or moved.
  slotTaken,

  /// Anything else.
  other,
}

/// One visit to the Book / Reschedule screen (decision AR).
class BookingState extends Equatable {
  const BookingState({
    this.type = AppointmentType.inClinic,
    this.date,
    this.slotsStatus = SlotsStatus.idle,
    this.slots = const [],
    this.time,
    this.submit = BookingSubmit.idle,
    this.failure,
    this.booking,
    this.rescheduled,
  });

  final AppointmentType type;

  /// The chosen clinic calendar day (plain date), or null.
  final DateTime? date;
  final SlotsStatus slotsStatus;

  /// Free times on [date] that haven't started ("HH:MM", clinic time).
  final List<String> slots;

  /// The chosen time, one of [slots].
  final String? time;
  final BookingSubmit submit;

  /// Set with [BookingSubmit.failed].
  final BookingFailure? failure;

  /// Set with [BookingSubmit.booked].
  final BookingResult? booking;

  /// Set with [BookingSubmit.rescheduled].
  final Appointment? rescheduled;

  bool get canSubmit => date != null && time != null && submit != BookingSubmit.submitting;

  BookingState copyWith({
    AppointmentType? type,
    DateTime? date,
    SlotsStatus? slotsStatus,
    List<String>? slots,
    String? Function()? time,
    BookingSubmit? submit,
    BookingFailure? Function()? failure,
    BookingResult? booking,
    Appointment? rescheduled,
  }) {
    return BookingState(
      type: type ?? this.type,
      date: date ?? this.date,
      slotsStatus: slotsStatus ?? this.slotsStatus,
      slots: slots ?? this.slots,
      time: time != null ? time() : this.time,
      submit: submit ?? this.submit,
      failure: failure != null ? failure() : this.failure,
      booking: booking ?? this.booking,
      rescheduled: rescheduled ?? this.rescheduled,
    );
  }

  @override
  List<Object?> get props => [type, date, slotsStatus, slots, time, submit, failure, booking, rescheduled];
}
