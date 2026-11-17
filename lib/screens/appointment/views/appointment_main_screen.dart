import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/appointment_links.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_bloc.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_event.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_state.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// Appointments tab (Stitch "Appointments" / "Appointments — Past",
/// decisions AP and AQ). The [AppointmentBloc] comes from AppShell, which
/// also owns the top bar and its "Book" action.
class AppointmentMainScreen extends StatefulWidget {
  const AppointmentMainScreen({super.key, this.onBook, this.onReschedule, this.now, this.openLink});

  /// Opens the Book screen (from the empty Upcoming state).
  final VoidCallback? onBook;

  /// Opens the Reschedule screen for an appointment (8e).
  final ValueChanged<Appointment>? onReschedule;

  /// The clock for Upcoming / Past and "Today" (injectable for tests).
  final DateTime Function()? now;

  /// Opens a Meet / maps / phone link (injectable for tests).
  final Future<bool> Function(Uri uri)? openLink;

  static const String upcomingLabel = 'Upcoming';
  static const String pastLabel = 'Past';
  static const String emergencyTitle = 'Emergency?';
  static const String emergencyMessage = "Go to the nearest emergency department. Don't wait for an appointment.";
  static const String noLinkNote = 'The link is in your calendar invite.';
  static const String joinCallLabel = 'Join call';
  static const String directionsLabel = 'Directions';
  static const String callClinicLabel = 'Call clinic';
  static const String rescheduleLabel = 'Reschedule';
  static const String cancelLabel = 'Cancel';
  static const String cancelTitle = 'Cancel appointment?';
  static const String cancelMessage = "This can't be undone.";
  static const String cancelConfirmLabel = 'Cancel appointment';
  static const String cancelKeepLabel = 'Keep appointment';
  static const String cancelledMessage = 'Appointment cancelled.';
  static const String cancelFailedMessage = "Couldn't cancel the appointment. Try again.";
  static const String linkFailedMessage = "Couldn't open that on this phone.";
  static const String emptyUpcomingTitle = 'No upcoming appointments';
  static const String emptyUpcomingMessage = 'Book a check with your clinic.';
  static const String bookLabel = 'Book';
  static const String emptyPastTitle = 'No past appointments';
  static const String emptyPastMessage = 'Past and cancelled appointments will appear here.';
  static const String loadingTitle = 'Loading your appointments…';
  static const String loadFailedTitle = "Couldn't load your appointments";
  static const String loadFailedMessage = 'Check your connection and try again.';
  static const String tryAgainLabel = 'Try again';

  @override
  State<AppointmentMainScreen> createState() => _AppointmentMainScreenState();
}

class _AppointmentMainScreenState extends State<AppointmentMainScreen> {
  int _tab = 0;

  DateTime _now() => (widget.now ?? DateTime.now)();

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(Uri uri) async {
    final opened = await (widget.openLink ?? openAppointmentLink)(uri);
    if (!opened && mounted) _snack(AppointmentMainScreen.linkFailedMessage);
  }

  Future<void> _confirmCancel(Appointment appointment) async {
    final bloc = context.read<AppointmentBloc>();
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        tone: AppDialogTone.destructive,
        title: AppointmentMainScreen.cancelTitle,
        message: AppointmentMainScreen.cancelMessage,
        primaryAction: AppButton(
          label: AppointmentMainScreen.cancelConfirmLabel,
          variant: AppButtonVariant.destructive,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
        secondaryAction: AppButton(
          label: AppointmentMainScreen.cancelKeepLabel,
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.pop(dialogContext, false),
        ),
      ),
    );
    if (confirmed == true) bloc.add(AppointmentCancelRequested(appointmentId: appointment.id));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AppointmentBloc, AppointmentState>(
      listenWhen: (prev, curr) => prev.status != curr.status,
      listener: (context, state) {
        if (state.status == AppointmentStatus.cancelSuccess) {
          _snack(AppointmentMainScreen.cancelledMessage);
        } else if (state.status == AppointmentStatus.error && state.failure == AppointmentFailure.cancel) {
          _snack(AppointmentMainScreen.cancelFailedMessage);
        }
      },
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
              child: SegmentedControl(
                options: const [
                  SegmentOption(label: AppointmentMainScreen.upcomingLabel),
                  SegmentOption(label: AppointmentMainScreen.pastLabel),
                ],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
            ),
            // On both tabs (decision AP).
            const Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
              child: InfoBanner(
                tone: InfoBannerTone.warning,
                title: AppointmentMainScreen.emergencyTitle,
                message: AppointmentMainScreen.emergencyMessage,
              ),
            ),
            Expanded(child: _body(state)),
          ],
        );
      },
    );
  }

  Widget _body(AppointmentState state) {
    final hasList = state.appointments.isNotEmpty;
    if (!hasList && (state.status == AppointmentStatus.initial || state.status == AppointmentStatus.loading)) {
      return const StateView(kind: StateViewKind.loading, title: AppointmentMainScreen.loadingTitle);
    }
    if (!hasList && state.failure == AppointmentFailure.load) {
      return _scrollable(StateView(
        kind: StateViewKind.error,
        title: AppointmentMainScreen.loadFailedTitle,
        message: AppointmentMainScreen.loadFailedMessage,
        actionLabel: AppointmentMainScreen.tryAgainLabel,
        onAction: () => context.read<AppointmentBloc>().add(const AppointmentFetchRequested()),
      ));
    }

    final now = _now();
    final upcoming = _tab == 0;
    final items = upcoming ? state.upcoming(now) : state.past(now);
    if (items.isEmpty) {
      return _scrollable(upcoming
          ? StateView(
              kind: StateViewKind.empty,
              icon: Icons.event_outlined,
              title: AppointmentMainScreen.emptyUpcomingTitle,
              message: AppointmentMainScreen.emptyUpcomingMessage,
              actionLabel: widget.onBook == null ? null : AppointmentMainScreen.bookLabel,
              onAction: widget.onBook,
            )
          : const StateView(
              kind: StateViewKind.empty,
              icon: Icons.history,
              title: AppointmentMainScreen.emptyPastTitle,
              message: AppointmentMainScreen.emptyPastMessage,
            ));
    }

    final cancelling = state.status == AppointmentStatus.cancelling;
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, i) {
        final a = items[i];
        final status = cardStatusOf(a, now);
        final isUpcoming = status == AppointmentCardStatus.booked || status == AppointmentCardStatus.today;
        final type = cardTypeOf(a);
        return AppointmentCard(
          key: ValueKey(a.id),
          start: appointmentStart(a),
          status: status,
          type: type,
          clinicName: state.clinic?.name,
          location: a.location ?? state.clinic?.address,
          note: isUpcoming && type == AppointmentCardType.video && joinCallUri(a) == null
              ? AppointmentMainScreen.noLinkNote
              : null,
          actions: isUpcoming ? _actions(a, state.clinic, now, cancelling: cancelling) : null,
        );
      },
    );
  }

  /// Join call (video, with a link) or Directions (in clinic), Call clinic,
  /// Reschedule, Cancel. Actions without a target are hidden; Reschedule
  /// also once the appointment has started or has no calendar event
  /// (reschedule-slot refuses both).
  Widget _actions(Appointment a, ClinicSettings? clinic, DateTime now, {required bool cancelling}) {
    final reschedule = widget.onReschedule;
    final canReschedule = reschedule != null && a.googleEventId != null && now.isBefore(appointmentStart(a));
    final join = joinCallUri(a);
    final directions = directionsUri(a, clinic);
    final call = callClinicUri(clinic);
    AppButton action(String label, IconData icon, VoidCallback? onPressed) => AppButton(
          label: label,
          leading: Icon(icon),
          variant: AppButtonVariant.text,
          size: AppButtonSize.compact,
          expand: false,
          onPressed: onPressed,
        );
    return Wrap(
      spacing: AppSpacing.xs,
      children: [
        if (join != null) action(AppointmentMainScreen.joinCallLabel, Icons.videocam_outlined, () => _open(join)),
        if (directions != null)
          action(AppointmentMainScreen.directionsLabel, Icons.directions_outlined, () => _open(directions)),
        if (call != null) action(AppointmentMainScreen.callClinicLabel, Icons.call_outlined, () => _open(call)),
        if (canReschedule)
          action(AppointmentMainScreen.rescheduleLabel, Icons.edit_calendar_outlined, () => reschedule(a)),
        action(AppointmentMainScreen.cancelLabel, Icons.close, cancelling ? null : () => _confirmCancel(a)),
      ],
    );
  }

  /// Keeps a state view scrollable (large text, short screens).
  Widget _scrollable(Widget child) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: (constraints.maxHeight - 2 * AppSpacing.md).clamp(0, double.infinity)),
            child: Center(child: child),
          ),
        ),
      );
}
