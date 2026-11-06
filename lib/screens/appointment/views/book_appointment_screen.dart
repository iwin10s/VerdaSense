import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:add_2_calendar/add_2_calendar.dart';
import '../blocs/appointment_bloc.dart';
import '../blocs/appointment_event.dart';
import '../blocs/appointment_state.dart';
import 'package:verdasense/theme/app_gradients.dart';

class BookAppointmentScreen extends StatefulWidget {
  final String? userClinicLocation;
  final String? patientName;
  final String? patientEmail;
  final String? patientPhone;

  const BookAppointmentScreen({
    super.key,
    this.userClinicLocation, // kept for backward compatibility if passed by main screen
    this.patientName,
    this.patientEmail,
    this.patientPhone,
  });

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  DateTime? selectedDate;
  String? selectedTime;
  List<String> availableSlots = [];
  bool isLoadingSlots = false;
  String slotError = '';

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime now = DateTime.now();
    final DateTime initialDate = selectedDate ?? now.add(const Duration(days: 1));
    final DateTime firstDate = now;
    final DateTime lastDate = now.add(const Duration(days: 90)); // 3 months ahead

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isBefore(firstDate) ? firstDate : initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
        selectedTime = null; // reset time selection
      });
      _fetchSlotsForDate(picked);
    }
  }

  Future<void> _fetchSlotsForDate(DateTime date) async {
    setState(() {
      isLoadingSlots = true;
      slotError = '';
      availableSlots = [];
    });

    final dateStr = "${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    try {
      final res = await Supabase.instance.client.functions.invoke(
        'get-slots',
        body: {'date': dateStr},
      );

      if (res.status == 200) {
        final data = res.data;
        if (data != null && data['available'] != null) {
          setState(() {
            availableSlots = List<String>.from(data['available']);
            isLoadingSlots = false;
          });
        }
      } else {
        throw Exception(res.data?['error'] ?? 'Unknown error');
      }
    } catch (e) {
      log('Error fetching slots: $e');
      setState(() {
        slotError = 'Failed to load slots: $e';
        isLoadingSlots = false;
      });
    }
  }

  void _bookAppointment() {
    if (selectedDate == null || selectedTime == null) return;
    
    final pName = widget.patientName?.trim() ?? '';
    final pPhone = widget.patientPhone?.trim() ?? '';

    if (pName.isEmpty || pPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please update your name and phone number in your Profile first.')),
      );
      return;
    }

    context.read<AppointmentBloc>().add(
          AppointmentBookRequested(
            date: selectedDate!,
            time: selectedTime!,
            patientName: pName,
            phone: pPhone,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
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
            title: const Text('Book Appointment'),
            elevation: 0,
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.black,
          ),
          body: BlocConsumer<AppointmentBloc, AppointmentState>(
            listener: (context, state) {
              if (state.status == AppointmentStatus.bookSuccess) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Appointment booked successfully!')),
                );
                context.read<AppointmentBloc>().add(const AppointmentFetchRequested());

                if (selectedDate != null && selectedTime != null) {
                  final timeParts = selectedTime!.split(':');
                  final startDate = DateTime(
                    selectedDate!.year,
                    selectedDate!.month,
                    selectedDate!.day,
                    int.parse(timeParts[0]),
                    int.parse(timeParts[1]),
                  );
                  Add2Calendar.addEvent2Cal(
                    Event(
                      title: 'Clinic Appointment',
                      description: 'Wound care appointment booked via VerdaSense.',
                      startDate: startDate,
                      endDate: startDate.add(const Duration(hours: 1)),
                    ),
                  );
                }

                Navigator.pop(context);
              } else if (state.status == AppointmentStatus.error) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: \${state.errorMessage}')),
                );
                // Refresh slots in case the slot was just taken
                if (selectedDate != null) {
                  _fetchSlotsForDate(selectedDate!);
                }
              }
            },
            builder: (context, state) {
              final isBooking = state.status == AppointmentStatus.booking;

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((widget.patientName?.isEmpty ?? true) || (widget.patientPhone?.isEmpty ?? true))
                      Container(
                        margin: const EdgeInsets.only(bottom: 24),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Please update your Name and Phone Number in your Profile before booking.',
                                style: TextStyle(color: Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),

                    _buildSectionHeader('STEP 1: SELECT DATE'),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () => _selectDate(context),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month, color: Colors.blueGrey),
                            const SizedBox(width: 8),
                            Text(
                              selectedDate != null
                                  ? DateFormat('MMM dd, yyyy').format(selectedDate!)
                                  : 'Tap to select date',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: selectedDate != null ? FontWeight.bold : FontWeight.normal,
                                color: selectedDate != null ? Colors.black : Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    if (selectedDate != null) ...[
                      _buildSectionHeader('STEP 2: SELECT TIME SLOT'),
                      const SizedBox(height: 8),
                      _buildSlotsGrid(),
                      const SizedBox(height: 40),
                    ],

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: (isBooking || selectedTime == null) ? null : _bookAppointment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          disabledBackgroundColor: Colors.grey.shade300,
                        ),
                        child: isBooking
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Text(
                                'CONFIRM BOOKING',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: Colors.blueGrey,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildSlotsGrid() {
    if (isLoadingSlots) {
      return Container(
        height: 150,
        alignment: Alignment.center,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Checking calendar availability...', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (slotError.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade700),
            const SizedBox(width: 12),
            Expanded(child: Text(slotError, style: TextStyle(color: Colors.red.shade900))),
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => _fetchSlotsForDate(selectedDate!),
            )
          ],
        ),
      );
    }

    if (availableSlots.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Row(
          children: [
            Icon(Icons.event_busy, color: Colors.amber.shade800),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'No available slots for this date. Please select another date.',
                style: TextStyle(color: Colors.black87),
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 2.5,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: availableSlots.length,
      itemBuilder: (context, index) {
        final slot = availableSlots[index];
        final isSelected = selectedTime == slot;

        return InkWell(
          onTap: () {
            setState(() {
              selectedTime = slot;
            });
          },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isSelected ? Theme.of(context).colorScheme.primary : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
                width: isSelected ? 2 : 1,
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      )
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              slot,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : Colors.black87,
              ),
            ),
          ),
        );
      },
    );
  }
}
