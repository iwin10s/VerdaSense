import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';
import 'package:verdasense/screens/appointment/blocs/booking_cubit.dart';
import 'package:verdasense/screens/appointment/widgets/calendar_month_grid.dart';
import 'package:verdasense/screens/appointment/widgets/time_slot_grid.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Opens the phone's "add event" screen; returns whether it opened.
typedef AddToCalendar = Future<bool> Function(Event event);

/// Book appointment (Stitch "Book appointment" + "Appointment Booked —
/// Centered", decisions AP and AR). With [rescheduling] the same screen
/// moves that appointment instead (8e): the type is fixed and the button
/// reads "Confirm new time".
///
/// Creates its own [BookingCubit]; the shell reloads the list when it closes.
class BookAppointmentScreen extends StatelessWidget {
  const BookAppointmentScreen({
    super.key,
    this.rescheduling,
    this.patientName,
    this.patientEmail,
    this.patientPhone,
    this.clinic,
    this.now,
    this.addToCalendar,
    this.onGoToProfile,
  });

  /// The appointment to move; null books a new one.
  final Appointment? rescheduling;
  final String? patientName;

  /// The sign-in email (the invite goes there, server side).
  final String? patientEmail;
  final String? patientPhone;

  /// For the success dialog's place line; null hides it.
  final ClinicSettings? clinic;

  /// Injectable clock (tests).
  final DateTime Function()? now;

  /// Injectable "Add to calendar" (tests).
  final AddToCalendar? addToCalendar;

  /// The profile banner's "Go to Profile" (closes Book, opens Edit profile;
  /// decision AT). Null hides the button.
  final VoidCallback? onGoToProfile;

  static const String bookTitle = 'Book appointment';
  static const String rescheduleTitle = 'Reschedule';
  static const String typeTitle = 'Appointment type';
  static const String inClinicLabel = 'In clinic';
  static const String videoLabel = 'Video call';
  static const String dateTitle = 'Choose a date';
  static const String timeTitle = 'Choose a time';
  static const String currentlyPrefix = 'Currently';
  static const String profileMissing = 'Add your name and phone number in Profile before booking.';
  static const String goToProfileLabel = 'Go to Profile';
  static const String confirmLabel = 'Confirm booking';
  static const String confirmNewTimeLabel = 'Confirm new time';
  static const String slotTakenMessage = 'That time was just taken. Choose another time.';
  static const String bookFailedMessage = "Couldn't book the appointment. Try again.";
  static const String rescheduleFailedMessage = "Couldn't move the appointment. Try again.";
  static const String bookedTitle = 'Appointment booked';
  static const String rescheduledTitle = 'Appointment rescheduled';
  static const String videoDetail = 'Join from Appointments or your calendar invite.';
  static const String addToCalendarLabel = 'Add to calendar';
  static const String calendarFailedMessage = "Couldn't open your calendar.";
  static const String doneLabel = 'Done';
  static const String calendarEventTitle = 'VerdaSense appointment';

  static String inviteLine(String email) => "We'll send a calendar invite to $email.";
  static String updatedInviteLine(String email) => "We'll send the updated invite to $email.";
  static String invitedNote(String email) => "We've sent a calendar invite to $email.";

  /// "That time was just taken. Your appointment is still on Wed, 18 Nov 2026 · 10:00 AM."
  static String rescheduleTakenMessage(DateTime start) =>
      'That time was just taken. Your appointment is still on ${formatWeekdayDate(start)} · ${formatTime(start)}.';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => BookingCubit(
        appointmentRepository: context.read<AppointmentRepository>(),
        original: rescheduling,
        now: now,
      ),
      child: _BookView(screen: this),
    );
  }
}

class _BookView extends StatelessWidget {
  const _BookView({required this.screen});

  final BookAppointmentScreen screen;

  DateTime _now() => (screen.now ?? DateTime.now)();
  bool get _reschedule => screen.rescheduling != null;
  String get _email => screen.patientEmail?.trim() ?? '';
  String get _name => screen.patientName?.trim() ?? '';
  String get _phone => screen.patientPhone?.trim() ?? '';
  bool get _profileMissing => !_reschedule && (_name.isEmpty || _phone.isEmpty);

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _onState(BuildContext context, BookingState state) {
    switch (state.submit) {
      case BookingSubmit.failed:
        final original = screen.rescheduling;
        _snack(
          context,
          state.failure == BookingFailure.slotTaken
              ? (original == null
                  ? BookAppointmentScreen.slotTakenMessage
                  : BookAppointmentScreen.rescheduleTakenMessage(appointmentStart(original)))
              : (_reschedule ? BookAppointmentScreen.rescheduleFailedMessage : BookAppointmentScreen.bookFailedMessage),
        );
      case BookingSubmit.booked:
        final result = state.booking;
        if (result != null) _showDone(context, result.appointment, booking: result);
      case BookingSubmit.rescheduled:
        final moved = state.rescheduled;
        if (moved != null) _showDone(context, moved);
      case BookingSubmit.idle:
      case BookingSubmit.submitting:
        break;
    }
  }

  /// The success dialog. Done, the close button and tapping outside all
  /// close the dialog and this screen (the list then reloads).
  Future<void> _showDone(BuildContext context, Appointment appointment, {BookingResult? booking}) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final offerCalendar = booking != null && !booking.inviteSent;
    await showAppDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        tone: AppDialogTone.success,
        showClose: true,
        title: booking != null ? BookAppointmentScreen.bookedTitle : BookAppointmentScreen.rescheduledTitle,
        content: _Summary(
          appointment: appointment,
          clinic: screen.clinic,
          note: booking != null && booking.inviteSent && (booking.inviteEmail ?? '').isNotEmpty
              ? BookAppointmentScreen.invitedNote(booking.inviteEmail!)
              : null,
        ),
        primaryAction: AppButton(
          label: BookAppointmentScreen.doneLabel,
          trailing: const Icon(Icons.arrow_forward),
          onPressed: () => Navigator.pop(dialogContext),
        ),
        // Only when Google didn't send an invite (decision AP).
        secondaryAction: offerCalendar
            ? AppButton(
                label: BookAppointmentScreen.addToCalendarLabel,
                variant: AppButtonVariant.secondary,
                leading: const Icon(Icons.edit_calendar_outlined),
                onPressed: () async {
                  final ok = await _addToCalendar(appointment);
                  if (!ok) messenger.showSnackBar(const SnackBar(content: Text(BookAppointmentScreen.calendarFailedMessage)));
                },
              )
            : null,
      ),
    );
    if (navigator.mounted) navigator.pop();
  }

  Future<bool> _addToCalendar(Appointment a) async {
    final start = appointmentStart(a).toLocal();
    final event = Event(
      title: BookAppointmentScreen.calendarEventTitle,
      location: a.type == AppointmentType.video ? a.meetLink : (a.location ?? screen.clinic?.address),
      startDate: start,
      endDate: start.add(kAppointmentLength),
    );
    try {
      return await (screen.addToCalendar ?? Add2Calendar.addEvent2Cal)(event);
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final original = screen.rescheduling;
    // Back (system back, Android back, iOS swipe) is blocked while booking or
    // moving, so the result dialog isn't lost (decision AV).
    return BlocSelector<BookingCubit, BookingState, bool>(
      selector: (s) => s.submit == BookingSubmit.submitting,
      builder: (context, submitting) => PopScope(
        canPop: !submitting,
        child: _scaffold(context, original),
      ),
    );
  }

  Widget _scaffold(BuildContext context, Appointment? original) {
    return Scaffold(
      appBar: AppTopBar.detail(
        title: _reschedule ? BookAppointmentScreen.rescheduleTitle : BookAppointmentScreen.bookTitle,
      ),
      body: BlocConsumer<BookingCubit, BookingState>(
        listenWhen: (prev, curr) => prev.submit != curr.submit,
        listener: _onState,
        builder: (context, state) {
          final cubit = context.read<BookingCubit>();
          final now = _now();
          final firstDay = clinicToday(now);
          var step = 0;
          String nextStep() => 'Step ${++step}';

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_profileMissing) ...[
                    InfoBanner(
                      tone: InfoBannerTone.warning,
                      message: BookAppointmentScreen.profileMissing,
                      trailing: screen.onGoToProfile == null
                          ? null
                          : AppButton(
                              label: BookAppointmentScreen.goToProfileLabel,
                              variant: AppButtonVariant.tonal,
                              size: AppButtonSize.compact,
                              expand: false,
                              onPressed: screen.onGoToProfile,
                            ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (original != null) ...[
                    _CurrentCard(appointment: original),
                    const SizedBox(height: AppSpacing.md),
                  ] else ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _StepHeading(step: nextStep(), title: BookAppointmentScreen.typeTitle),
                          const SizedBox(height: AppSpacing.smd),
                          _TypeChoice(selected: state.type, onSelected: cubit.typeSelected),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StepHeading(step: nextStep(), title: BookAppointmentScreen.dateTitle),
                        const SizedBox(height: AppSpacing.sm),
                        CalendarMonthGrid(
                          firstDay: firstDay,
                          lastDay: lastBookableDay(now),
                          selectedDay: state.date,
                          initialMonth: original?.date,
                          onDaySelected: cubit.dateSelected,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _StepHeading(step: nextStep(), title: BookAppointmentScreen.timeTitle),
                        const SizedBox(height: AppSpacing.smd),
                        TimeSlotGrid(
                          state: switch (state.slotsStatus) {
                            SlotsStatus.idle => TimeSlotGridState.noDate,
                            SlotsStatus.loading => TimeSlotGridState.loading,
                            SlotsStatus.loaded => TimeSlotGridState.loaded,
                            SlotsStatus.failure => TimeSlotGridState.error,
                          },
                          slots: [
                            for (final s in state.slots)
                              if (state.date case final date?)
                                TimeSlotOption(value: s, label: formatTime(slotStart(date, s))),
                          ],
                          selected: state.time,
                          onSelected: cubit.timeSelected,
                          onRetry: cubit.retrySlots,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: _reschedule ? BookAppointmentScreen.confirmNewTimeLabel : BookAppointmentScreen.confirmLabel,
                    isLoading: state.submit == BookingSubmit.submitting,
                    onPressed: state.canSubmit && !_profileMissing
                        ? () => cubit.submit(patientName: _name, phone: _phone)
                        : null,
                  ),
                  if (_email.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.smd),
                    Text(
                      _reschedule
                          ? BookAppointmentScreen.updatedInviteLine(_email)
                          : BookAppointmentScreen.inviteLine(_email),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "STEP 1" over "Appointment type".
class _StepHeading extends StatelessWidget {
  const _StepHeading({required this.step, required this.title});

  final String step;
  final String title;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: step, style: SectionHeaderStyle.overline),
          const SizedBox(height: AppSpacing.xs),
          SectionHeader(title: title),
        ],
      ),
    );
  }
}

/// In clinic / Video call (booking only).
class _TypeChoice extends StatelessWidget {
  const _TypeChoice({required this.selected, required this.onSelected});

  final AppointmentType selected;
  final ValueChanged<AppointmentType> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget chip(AppointmentType type, String label, IconData icon) => SelectChip(
          key: ValueKey('type-${type.value}'),
          label: label,
          icon: icon,
          selected: selected == type,
          onTap: () => onSelected(type),
        );
    final inClinic = chip(AppointmentType.inClinic, BookAppointmentScreen.inClinicLabel, Icons.location_on_outlined);
    final video = chip(AppointmentType.video, BookAppointmentScreen.videoLabel, Icons.videocam_outlined);
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [inClinic, const SizedBox(height: AppSpacing.sm), video],
      );
    }
    return Row(
      children: [
        Expanded(child: inClinic),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: video),
      ],
    );
  }
}

/// Reschedule: the fixed type and the current time.
class _CurrentCard extends StatelessWidget {
  const _CurrentCard({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final start = appointmentStart(appointment);
    final video = appointment.type == AppointmentType.video;
    return AppCard(
      variant: AppCardVariant.subtle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SummaryRow(
            icon: video ? Icons.videocam_outlined : Icons.location_on_outlined,
            title: video ? BookAppointmentScreen.videoLabel : BookAppointmentScreen.inClinicLabel,
          ),
          const SizedBox(height: AppSpacing.smd),
          _SummaryRow(
            icon: Icons.event_outlined,
            title: '${BookAppointmentScreen.currentlyPrefix}: ${formatWeekdayDate(start)}',
            detail: formatTime(start),
          ),
        ],
      ),
    );
  }
}

/// The success dialog's summary: when, and where / how.
class _Summary extends StatelessWidget {
  const _Summary({required this.appointment, this.clinic, this.note});

  final Appointment appointment;
  final ClinicSettings? clinic;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final start = appointmentStart(appointment);
    final video = appointment.type == AppointmentType.video;
    final place = [?clinic?.name, ?(appointment.location ?? clinic?.address)].join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          variant: AppCardVariant.subtle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SummaryRow(icon: Icons.event_outlined, title: formatWeekdayDate(start), detail: formatTime(start)),
              const SizedBox(height: AppSpacing.smd),
              video
                  ? const _SummaryRow(
                      icon: Icons.videocam_outlined,
                      title: BookAppointmentScreen.videoLabel,
                      detail: BookAppointmentScreen.videoDetail,
                    )
                  : _SummaryRow(
                      icon: Icons.location_on_outlined,
                      title: BookAppointmentScreen.inClinicLabel,
                      detail: place.isEmpty ? null : place,
                    ),
            ],
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: AppSpacing.smd),
          Text(
            note!,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.icon, required this.title, this.detail});

  final IconData icon;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: icon, size: IconTileSize.sm),
          const SizedBox(width: AppSpacing.smd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.titleMd.copyWith(color: AppColors.textHeading)),
                if (detail != null)
                  Text(detail!, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
