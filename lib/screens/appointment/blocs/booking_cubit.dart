import 'dart:developer';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:bloc/bloc.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';

import 'booking_state.dart';

export 'booking_state.dart';

/// The Book / Reschedule screen's state (decision AR): type, day, free
/// times, the chosen time and the submit. Created for each visit to the
/// screen; the shared AppointmentBloc reloads the list when it closes.
class BookingCubit extends Cubit<BookingState> {
  BookingCubit({
    required AppointmentRepository appointmentRepository,
    this.original,
    DateTime Function()? now,
  })  : _repository = appointmentRepository,
        _now = now ?? DateTime.now,
        super(BookingState(type: original?.type ?? AppointmentType.inClinic));

  final AppointmentRepository _repository;
  final DateTime Function() _now;

  /// The appointment being rescheduled; null when booking.
  final Appointment? original;

  bool get isReschedule => original != null;

  /// Only the latest slots request may update the state.
  int _slotsRequest = 0;

  /// Booking only: the type is fixed when rescheduling.
  void typeSelected(AppointmentType type) {
    if (isReschedule || type == state.type) return;
    emit(state.copyWith(type: type));
  }

  Future<void> dateSelected(DateTime day) async {
    final date = DateTime(day.year, day.month, day.day);
    emit(state.copyWith(date: date, time: () => null, slots: const [], slotsStatus: SlotsStatus.loading));
    await _loadSlots(date);
  }

  /// "Try again" after the times failed to load.
  Future<void> retrySlots() async {
    final date = state.date;
    if (date == null) return;
    emit(state.copyWith(slotsStatus: SlotsStatus.loading));
    await _loadSlots(date);
  }

  void timeSelected(String time) {
    if (!state.slots.contains(time)) return;
    emit(state.copyWith(time: () => time));
  }

  Future<void> _loadSlots(DateTime date) async {
    final request = ++_slotsRequest;
    try {
      final free = await _repository.getAvailableSlots(date);
      if (request != _slotsRequest || isClosed) return;
      final o = original;
      final slots = [
        for (final s in slotsNotStarted(date, free, _now()))
          // The current time is never offered as a new one.
          if (o == null || slotStart(date, s) != appointmentStart(o)) s,
      ];
      emit(state.copyWith(
        slots: slots,
        slotsStatus: SlotsStatus.loaded,
        time: () => slots.contains(state.time) ? state.time : null,
      ));
    } catch (e) {
      if (request != _slotsRequest || isClosed) return;
      log('Slots not loaded: $e');
      emit(state.copyWith(slots: const [], slotsStatus: SlotsStatus.failure, time: () => null));
    }
  }

  /// Books (or moves [original] to) the chosen day and time. [patientName]
  /// and [phone] are only used when booking.
  Future<void> submit({String patientName = '', String phone = ''}) async {
    final date = state.date;
    final time = state.time;
    if (date == null || time == null || state.submit == BookingSubmit.submitting) return;
    emit(state.copyWith(submit: BookingSubmit.submitting, failure: () => null));
    try {
      final o = original;
      if (o == null) {
        final result = await _repository.bookAppointment(
          date: date,
          time: time,
          patientName: patientName,
          phone: phone,
          type: state.type,
        );
        emit(state.copyWith(submit: BookingSubmit.booked, booking: result));
      } else {
        final moved = await _repository.rescheduleAppointment(id: o.id, date: date, time: time);
        emit(state.copyWith(submit: BookingSubmit.rescheduled, rescheduled: moved));
      }
    } on SlotTakenException {
      // Nothing was booked or moved: clear the time and show what's free now.
      emit(state.copyWith(
        submit: BookingSubmit.failed,
        failure: () => BookingFailure.slotTaken,
        time: () => null,
        slotsStatus: SlotsStatus.loading,
      ));
      await _loadSlots(date);
    } catch (e) {
      log('Booking failed: $e');
      emit(state.copyWith(submit: BookingSubmit.failed, failure: () => BookingFailure.other));
    }
  }
}
