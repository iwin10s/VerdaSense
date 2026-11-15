import 'package:equatable/equatable.dart';

import 'appointment.dart';

/// What `bookAppointment` returns (decision AP): the new appointment and
/// whether Google sent the patient a calendar invite.
class BookingResult extends Equatable {
  const BookingResult({required this.appointment, required this.inviteSent, this.inviteEmail});

  final Appointment appointment;

  /// False → the app offers "Add to calendar" instead.
  final bool inviteSent;

  /// The address the invite went to (only when [inviteSent]).
  final String? inviteEmail;

  @override
  List<Object?> get props => [appointment, inviteSent, inviteEmail];
}
