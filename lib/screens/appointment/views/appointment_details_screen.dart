import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../blocs/appointment_bloc.dart';
import '../blocs/appointment_event.dart';
import '../blocs/appointment_state.dart';
import 'package:verdasense/theme/app_gradients.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/appointment/views/book_appointment_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class AppointmentDetailsScreen extends StatelessWidget {
  final Appointment appointment;

  const AppointmentDetailsScreen({super.key, required this.appointment});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('EEEE, MMMM dd, yyyy');
    final daysUntil = appointment.date.difference(DateTime.now()).inDays;
    final bool isActive = () {
      if (appointment.status != 'confirmed') return false;
      try {
        final timeParts = appointment.time.split(':');
        final hour = int.parse(timeParts[0]);
        final minute = int.parse(timeParts[1]);
        final appointmentDateTime = DateTime(
          appointment.date.year,
          appointment.date.month,
          appointment.date.day,
          hour,
          minute,
        );
        return !appointmentDateTime.isBefore(DateTime.now());
      } catch (_) {
        return appointment.date.isAfter(DateTime.now());
      }
    }();

    return Stack(
      children: [
        Container(color: Colors.transparent),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppGradients.topRight),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppGradients.bottomLeft),
          ),
        ),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('Appointment Details'),
            elevation: 0,
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.black,
          ),
          body: BlocConsumer<AppointmentBloc, AppointmentState>(
            listener: (context, state) {
              if (state.status == AppointmentStatus.cancelSuccess) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Appointment cancelled successfully.'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
                context.read<AppointmentBloc>().add(const AppointmentFetchRequested());
                Navigator.pop(context);
              } else if (state.status == AppointmentStatus.error) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: ${state.errorMessage}')),
                );
              }
            },
            builder: (context, state) {
              final isCancelling = state.status == AppointmentStatus.cancelling;
              final profileState = context.read<ProfileBloc>().state;
              final clinicName = profileState.clinicName.isNotEmpty ? profileState.clinicName : 'Clinic';
              final clinicPhone = profileState.clinicPhone;
              final clinicLocation = profileState.clinicLocation;

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Status Banner ──
                    _buildStatusBanner(context, isActive, daysUntil),
                    const SizedBox(height: 20),

                    // ── Patient Info Card ──
                    _buildInfoCard(
                      context,
                      icon: Icons.person_outline,
                      iconColor: Colors.lightBlue.shade700,
                      iconBgColor: Colors.lightBlue.withValues(alpha: 0.08),
                      title: 'Patient Name',
                      value: appointment.patientName,
                    ),
                    const SizedBox(height: 12),

                    // ── Phone Card ──
                    _buildPhoneCard(context),
                    const SizedBox(height: 12),

                    // ── Clinic Card ──
                    if (clinicPhone.isNotEmpty || clinicLocation.isNotEmpty)
                      _buildClinicCard(context, clinicName, clinicPhone, clinicLocation),
                    if (clinicPhone.isNotEmpty || clinicLocation.isNotEmpty)
                      const SizedBox(height: 12),

                    // ── Schedule Card ──
                    _buildScheduleCard(context, dateFormat),
                    const SizedBox(height: 12),

                    // ── Booking Info Card ──
                    if (appointment.createdAt != null)
                      _buildInfoCard(
                        context,
                        icon: Icons.receipt_long_outlined,
                        iconColor: Colors.lightBlue.shade700,
                        iconBgColor: Colors.lightBlue.withValues(alpha: 0.08),
                        title: 'Booked On',
                        value: DateFormat('MMM dd, yyyy – hh:mm a').format(appointment.createdAt!),
                      ),

                    if (isActive) ...[
                      const SizedBox(height: 24),
                      // ── 4-button action grid ──
                      Row(
                        children: [
                          if (clinicPhone.isNotEmpty)
                            Expanded(
                              child: _buildActionButton(
                                icon: Icons.phone_rounded,
                                label: 'Call Clinic',
                                color: Colors.lightBlue.shade800,
                                bg: Colors.lightBlue.withValues(alpha: 0.08),
                                onTap: () => _launchPhone(context, clinicPhone),
                              ),
                            ),
                          if (clinicPhone.isNotEmpty) const SizedBox(width: 10),
                          if (clinicLocation.isNotEmpty)
                            Expanded(
                              child: _buildActionButton(
                                icon: Icons.directions_rounded,
                                label: 'Directions',
                                color: Colors.lightBlue.shade800,
                                bg: Colors.lightBlue.withValues(alpha: 0.08),
                                onTap: () => _launchDirections(context, clinicLocation),
                              ),
                            ),
                          if (clinicLocation.isNotEmpty) const SizedBox(width: 10),
                          Expanded(
                            child: _buildActionButton(
                              icon: Icons.event_repeat_rounded,
                              label: 'Reschedule',
                              color: Colors.lightBlue.shade800,
                              bg: Colors.lightBlue.withValues(alpha: 0.08),
                              onTap: () => _openReschedule(context, profileState),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isCancelling ? null : () => _showCancelConfirmation(context),
                          icon: isCancelling
                              ? const SizedBox(
                                  height: 20, width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.grey),
                                )
                              : Icon(Icons.cancel_outlined, color: Colors.lightBlue.shade700),
                          label: Text(
                            isCancelling ? 'CANCELLING...' : 'CANCEL APPOINTMENT',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.lightBlue.withValues(alpha: 0.08),
                            foregroundColor: Colors.black87,
                            disabledBackgroundColor: Colors.grey.shade200,
                            disabledForegroundColor: Colors.black38,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner(BuildContext context, bool isActive, int daysUntil) {
    final Color bgColor;
    final Color textColor;
    final Color iconColor;
    final IconData icon;
    final String label;

    if (isActive) {
      bgColor = Colors.lightBlue.withValues(alpha: 0.08);
      textColor = Colors.black87;
      iconColor = Colors.lightBlue.shade700;
      icon = Icons.check_circle_outline;
      label = daysUntil > 0
          ? 'UPCOMING  •  IN $daysUntil DAY${daysUntil > 1 ? 'S' : ''}'
          : 'UPCOMING  •  TODAY';
    } else if (appointment.status == 'cancelled') {
      bgColor = Colors.grey.shade50;
      textColor = Colors.grey.shade700;
      iconColor = Colors.grey.shade600;
      icon = Icons.cancel_outlined;
      label = 'CANCELLED';
    } else {
      bgColor = Colors.grey.shade100;
      textColor = Colors.grey.shade700;
      iconColor = Colors.grey.shade600;
      icon = Icons.history;
      label = appointment.status.toUpperCase();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  // ── Phone Card ───────────────────────────────────────────────────────
  Widget _buildPhoneCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.lightBlue.withValues(alpha: 0.12),
            child: Icon(Icons.phone, color: Colors.lightBlue.shade700, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Contact Info',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  appointment.phone,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Patient Phone Number',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Clinic Card ───────────────────────────────────────────────────────
  Widget _buildClinicCard(BuildContext context, String clinicName, String clinicPhone, String clinicLocation) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.lightBlue.withValues(alpha: 0.12),
            child: Icon(Icons.local_hospital_rounded, color: Colors.lightBlue.shade700, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clinicName,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                if (clinicLocation.isNotEmpty) ...[  
                  const SizedBox(height: 2),
                  Text(
                    clinicLocation,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (clinicPhone.isNotEmpty) ...[  
                  const SizedBox(height: 2),
                  Text(
                    clinicPhone,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  ),
                ],
              ],
            ),
          ),
          if (clinicPhone.isNotEmpty)
            IconButton(
              onPressed: () => _launchPhone(context, clinicPhone),
              icon: const Icon(Icons.phone),
              color: Colors.lightBlue.shade700,
              style: IconButton.styleFrom(
                backgroundColor: Colors.lightBlue.withValues(alpha: 0.08),
                padding: const EdgeInsets.all(12),
              ),
            ),
        ],
      ),
    );
  }

  // ── Schedule Card ─────────────────────────────────────────────────────────
  Widget _buildScheduleCard(
      BuildContext context, DateFormat dateFormat) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Schedule',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 12),
          _buildScheduleRow(
            Icons.calendar_month,
            'Date',
            dateFormat.format(appointment.date),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1),
          ),
          _buildScheduleRow(
            Icons.access_time_rounded,
            'Time',
            appointment.time,
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.lightBlue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.grey.shade600, size: 20),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Info Card ─────────────────────────────────────────────────────────────
  Widget _buildInfoCard(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.grey.shade600, size: 22),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Meet Card ─────────────────────────────────────────────────────────────
  Widget _buildMeetCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.green.withValues(alpha: 0.12),
            child: Icon(Icons.videocam_rounded, color: Colors.green.shade700, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Google Meet',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  appointment.meetLink!,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _launchMeet(context, appointment.meetLink!),
            icon: const Icon(Icons.open_in_new),
            color: Colors.green.shade700,
            style: IconButton.styleFrom(
              backgroundColor: Colors.green.withValues(alpha: 0.08),
              padding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchMeet(BuildContext context, String meetLink) async {
    final uri = Uri.parse(meetLink);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Meet')),
      );
    }
  }

  // ── Cancel Confirmation Dialog ────────────────────────────────────────────
  void _showCancelConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.red.shade600, size: 28),
              const SizedBox(width: 10),
              const Text('Cancel Appointment'),
            ],
          ),
          content: const Text(
            'Are you sure you want to cancel this appointment? This action cannot be undone.',
            style: TextStyle(fontSize: 15, height: 1.4),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'KEEP',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                context.read<AppointmentBloc>().add(
                      AppointmentCancelRequested(appointmentId: appointment.id),
                    );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'YES, CANCEL',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Launch helpers ─────────────────────────────────────────────────────
  Future<void> _launchPhone(BuildContext context, String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open phone dialer')),
      );
    }
  }

  Future<void> _launchDirections(BuildContext context, String address) async {
    final encoded = Uri.encodeComponent(address);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps')),
      );
    }
  }

  void _openReschedule(BuildContext context, profileState) {
    final appointmentBloc = context.read<AppointmentBloc>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: appointmentBloc,
          child: BookAppointmentScreen(
            userClinicLocation: profileState.clinicLocation as String?,
            patientName: profileState.name as String?,
            patientEmail: profileState.email as String?,
            patientPhone: profileState.phone as String?,
          ),
        ),
      ),
    );
  }

  // ── Action button helper ───────────────────────────────────────────────
  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.lightBlue.shade700, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
