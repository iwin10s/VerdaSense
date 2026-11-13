import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../blocs/appointment_bloc.dart';
import '../blocs/appointment_event.dart';
import '../views/book_appointment_screen.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';

class AppointmentCard extends StatelessWidget {
  final Appointment appointment;

  const AppointmentCard({super.key, required this.appointment});

  bool get _isActive {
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
  }

  Future<void> _launchPhone(BuildContext context, String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open phone dialer')),
        );
      }
    }
  }

  Future<void> _launchDirections(BuildContext context, String address) async {
    final encoded = Uri.encodeComponent(address);
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps')),
        );
      }
    }
  }

  void _confirmCancel(BuildContext context) {
    final bloc = context.read<AppointmentBloc>();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red.shade600, size: 26),
            const SizedBox(width: 10),
            // Flexible: wraps on 360-wide phones instead of overflowing (Inter).
            const Flexible(child: Text('Cancel Appointment')),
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
            child: const Text('KEEP', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              bloc.add(AppointmentCancelRequested(appointmentId: appointment.id));
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('YES, CANCEL', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _openReschedule(BuildContext context) {
    final appointmentBloc = context.read<AppointmentBloc>();
    final profileState = context.read<ProfileBloc>().state;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: appointmentBloc,
          child: BookAppointmentScreen(
            userClinicLocation: profileState.clinicLocation,
            patientName: profileState.name,
            patientEmail: profileState.email,
            patientPhone: profileState.phone,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileBloc>().state;
    final clinicName = profileState.clinicName.isNotEmpty ? profileState.clinicName : 'Clinic';
    final clinicLocation = profileState.clinicLocation;
    final clinicPhone = profileState.clinicPhone;

    final dateFormat = DateFormat('EEE, MMM d, yyyy');
    final daysUntil = appointment.date.difference(DateTime.now()).inDays;

    // Status badge
    final Color statusColor;
    final String statusLabel;
    final IconData statusIcon;

    if (_isActive) {
      statusColor = Colors.lightBlue.shade800;
      statusIcon = Icons.check_circle_outline;
      statusLabel = daysUntil > 0
          ? 'In $daysUntil day${daysUntil > 1 ? 's' : ''}'
          : appointment.date.day == DateTime.now().day && appointment.date.month == DateTime.now().month && appointment.date.year == DateTime.now().year
              ? 'Today'
              : 'Completed';
    } else if (appointment.status == 'cancelled') {
      statusColor = Colors.grey.shade600;
      statusIcon = Icons.cancel_outlined;
      statusLabel = 'Cancelled';
    } else {
      statusColor = Colors.grey.shade600;
      statusIcon = Icons.history;
      statusLabel = 'Completed';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Status Row ─────────────────────────────────────────────────
            Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 18),
                const SizedBox(width: 8),
                Text(
                  statusLabel.toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    letterSpacing: 0.6,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.lightBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Appointment',
                    style: TextStyle(
                      color: Colors.lightBlue.shade900,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Patient name ─────────────────────────────────────────
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: Colors.lightBlue.withValues(alpha: 0.12),
                  child: Text(
                    appointment.patientName.isNotEmpty
                        ? appointment.patientName[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Colors.lightBlue.shade900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.patientName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        appointment.phone,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),
            Divider(height: 1, color: Colors.grey.shade100),
            const SizedBox(height: 14),

            // ── Date & Time row ─────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _infoChip(
                    context,
                    icon: Icons.calendar_month_outlined,
                    label: dateFormat.format(appointment.date),
                    color: Colors.lightBlue.shade800,
                    bg: Colors.lightBlue.withValues(alpha: 0.08),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _infoChip(
                    context,
                    icon: Icons.access_time_rounded,
                    label: appointment.time,
                    color: Colors.lightBlue.shade800,
                    bg: Colors.lightBlue.withValues(alpha: 0.08),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // ── Clinic location row ──────────────────────────────────
            if (clinicLocation.isNotEmpty)
              InkWell(
                onTap: clinicLocation.isNotEmpty
                    ? () => _launchDirections(context, clinicLocation)
                    : null,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.lightBlue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.location_on_rounded, color: Colors.lightBlue.shade700, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              clinicName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              clinicLocation,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.open_in_new, color: Colors.lightBlue.shade700, size: 16),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // ── Action buttons ───────────────────────────────────────
            if (_isActive) ...[
              Row(
                children: [
                  // Call clinic
                  if (clinicPhone.isNotEmpty)
                    Expanded(
                      child: _actionButton(
                        context,
                        icon: Icons.phone_rounded,
                        label: 'Call',
                        color: Colors.lightBlue.shade800,
                        bg: Colors.lightBlue.withValues(alpha: 0.08),
                        onTap: () => _launchPhone(context, clinicPhone),
                      ),
                    ),
                  if (clinicPhone.isNotEmpty) const SizedBox(width: 8),

                  // Directions
                  if (clinicLocation.isNotEmpty)
                    Expanded(
                      child: _actionButton(
                        context,
                        icon: Icons.directions_rounded,
                        label: 'Directions',
                        color: Colors.lightBlue.shade800,
                        bg: Colors.lightBlue.withValues(alpha: 0.08),
                        onTap: () => _launchDirections(context, clinicLocation),
                      ),
                    ),
                  if (clinicLocation.isNotEmpty) const SizedBox(width: 8),

                  // Reschedule
                  Expanded(
                    child: _actionButton(
                      context,
                      icon: Icons.event_repeat_rounded,
                      label: 'Reschedule',
                      color: Colors.lightBlue.shade800,
                      bg: Colors.lightBlue.withValues(alpha: 0.08),
                      onTap: () => _openReschedule(context),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Cancel
                  Expanded(
                    child: _actionButton(
                      context,
                      icon: Icons.cancel_outlined,
                      label: 'Cancel',
                      color: Colors.lightBlue.shade800,
                      bg: Colors.lightBlue.withValues(alpha: 0.08),
                      onTap: () => _confirmCancel(context),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.lightBlue.shade700, size: 14),
          const SizedBox(width: 6),
          // Flexible lets long dates wrap instead of overflowing (Inter is
          // wider than the old system font). Minimal fix; rebuilt in Batch 8.
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    BuildContext context, {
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
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.lightBlue.shade700, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
