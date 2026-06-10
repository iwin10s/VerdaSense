import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:appointment_repository/appointment_repository.dart';
import '../blocs/appointment_bloc.dart';
import '../blocs/appointment_event.dart';
import '../blocs/appointment_state.dart';
import '../widgets/appointment_card.dart';
import 'book_appointment_screen.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';

class AppointmentMainScreen extends StatelessWidget {
  const AppointmentMainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppointmentBloc(
        appointmentRepository: context.read<AppointmentRepository>(),
      )..add(const AppointmentFetchRequested()),
      child: const _AppointmentMainView(),
    );
  }
}

class _AppointmentMainView extends StatefulWidget {
  const _AppointmentMainView();

  @override
  State<_AppointmentMainView> createState() => _AppointmentMainViewState();
}

class _AppointmentMainViewState extends State<_AppointmentMainView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool _isPast(Appointment a) {
    try {
      final timeParts = a.time.split(':');
      final hour = int.parse(timeParts[0]);
      final minute = int.parse(timeParts[1]);
      
      final appointmentDateTime = DateTime(
        a.date.year,
        a.date.month,
        a.date.day,
        hour,
        minute,
      );
      return appointmentDateTime.isBefore(DateTime.now());
    } catch (e) {
      // Fallback if time parsing fails
      return a.date.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(25),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelColor: Colors.black,
                unselectedLabelColor: Colors.grey.shade600,
                labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                tabs: const [
                  Tab(text: 'Active'),
                  Tab(text: 'History'),
                ],
              ),
            ),
          ),
          // ── Emergency Disclaimer ────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade200, width: 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Emergency? ',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: Colors.orange.shade800,
                            ),
                          ),
                          TextSpan(
                            text: 'For accidents or trauma, please seek immediate treatment at the nearest emergency facility — do not wait for an appointment.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange.shade800,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: BlocBuilder<AppointmentBloc, AppointmentState>(
              builder: (context, state) {
                if (state.status == AppointmentStatus.loading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (state.status == AppointmentStatus.error) {
                  return Center(child: Text('Error: ${state.errorMessage}'));
                }

                final activeAppointments = state.appointments
                    .where((a) => a.status == 'confirmed' && !_isPast(a))
                    .toList();
                
                final historyAppointments = state.appointments
                    .where((a) => a.status == 'completed' || a.status == 'cancelled' || (a.status == 'confirmed' && _isPast(a)))
                    .toList();

                return TabBarView(
                  controller: _tabController,
                  children: [
                    // Active Tab
                    _buildAppointmentList(activeAppointments, 'No active appointments'),
                    // History Tab
                    _buildAppointmentList(historyAppointments, 'No appointment history'),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          final appointmentBloc = context.read<AppointmentBloc>();
          final profileState = context.read<ProfileBloc>().state;
          final clinicLocation = profileState.clinicLocation;
          final patientName = profileState.name;
          final patientEmail = profileState.email;
          final patientPhone = profileState.phone;

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => BlocProvider.value(
                value: appointmentBloc,
                child: BookAppointmentScreen(
                  userClinicLocation: clinicLocation,
                  patientName: patientName,
                  patientEmail: patientEmail,
                  patientPhone: patientPhone,
                ),
              ),
            ),
          );
        },
        backgroundColor: Colors.lightBlue.withValues(alpha: 0.08),
        elevation: 0,
        shape: const CircleBorder(),
        child: Icon(Icons.add, color: Colors.lightBlue.shade700, size: 28),
      ),
    );
  }

  Widget _buildAppointmentList(List<Appointment> appointments, String emptyMessage) {
    if (appointments.isEmpty) {
      return Center(
        child: Text(
          emptyMessage,
          style: const TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        return AppointmentCard(appointment: appointments[index]);
      },
    );
  }
}
