import 'dart:io';
import 'dart:developer';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/screens/profile/date_of_birth.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final UserRepository userRepository;

  ProfileBloc({required this.userRepository}) : super(const ProfileState()) {
    on<ProfileStarted>(_onProfileStarted);
    on<ProfileUpdated>(_onProfileUpdated);
    on<ProfilePhotoUpdated>(_onProfilePhotoUpdated);
    on<ProfileSignOutRequested>(_onSignOutRequested);
  }

  void _onProfileStarted(ProfileStarted event, Emitter<ProfileState> emit) {
    log('[ProfileBloc] Starting with user: ${event.user.userId}');
    emit(state.copyWith(
      userId: event.user.userId,
      name: event.user.name,
      email: event.user.email,
      phone: event.user.phone ?? '',
      dateOfBirth: event.user.dateOfBirth ?? '',
      clinicLocation: event.user.clinicLocation ?? '',
      clinicName: event.user.clinicName ?? '',
      clinicPhone: event.user.clinicPhone ?? '',
      profileImageUrl: (event.user.profileImageUrl != null && event.user.profileImageUrl!.isNotEmpty) ? event.user.profileImageUrl : null,
      clearLocalPath: true,
    ));
  }

  /// The user to write: [state] with the given changes. The date of birth is
  /// ISO or null (the column is a `date`; '' is rejected), and the clinic
  /// fields are passed back as loaded.
  MyUser _userFrom(ProfileState s, {String? name, String? phone, String? dateOfBirth, String? photo}) => MyUser(
        userId: s.userId,
        email: s.email,
        name: name ?? s.name,
        profileImageUrl: photo ?? s.profileImageUrl,
        phone: phone ?? s.phone,
        dateOfBirth: storeDateOfBirth(parseDateOfBirth(dateOfBirth ?? s.dateOfBirth)),
        clinicLocation: s.clinicLocation,
        clinicName: s.clinicName,
        clinicPhone: s.clinicPhone,
      );

  /// Saves first and only then shows the new values: a failed save keeps the
  /// saved ones (decision AT).
  Future<void> _onProfileUpdated(ProfileUpdated event, Emitter<ProfileState> emit) async {
    if (state.userId.isEmpty) {
      log('[ProfileBloc] Error: Cannot save, userId is empty');
      emit(state.copyWith(saveStatus: ProfileSaveStatus.failed));
      return;
    }
    final name = event.name?.trim();
    final phone = event.phone?.trim();
    final dob = event.dateOfBirth == null ? null : (storeDateOfBirth(parseDateOfBirth(event.dateOfBirth)) ?? '');
    emit(state.copyWith(saveStatus: ProfileSaveStatus.saving));
    try {
      await userRepository.setUserData(_userFrom(state, name: name, phone: phone, dateOfBirth: dob));
      emit(state.copyWith(
        name: name,
        phone: phone,
        dateOfBirth: dob,
        saveStatus: ProfileSaveStatus.saved,
      ));
    } catch (e) {
      log('[ProfileBloc] Error saving profile: $e');
      emit(state.copyWith(saveStatus: ProfileSaveStatus.failed));
    }
  }

  /// Shows the picked photo at once; a failed upload brings back the old one.
  Future<void> _onProfilePhotoUpdated(ProfilePhotoUpdated event, Emitter<ProfileState> emit) async {
    log('[ProfileBloc] New photo selected');
    emit(state.copyWith(localImagePath: event.path, photoStatus: ProfilePhotoStatus.uploading));
    try {
      if (state.userId.isEmpty) throw StateError('no user');
      final storagePath = await userRepository.uploadProfilePhoto(File(event.path), state.userId);
      await userRepository.setUserData(_userFrom(state, photo: storagePath));
      emit(state.copyWith(photoStatus: ProfilePhotoStatus.idle));
    } catch (e) {
      log('[ProfileBloc] Error uploading profile photo: $e');
      emit(state.copyWith(clearLocalPath: true, photoStatus: ProfilePhotoStatus.failed));
    }
  }

  Future<void> _onSignOutRequested(ProfileSignOutRequested event, Emitter<ProfileState> emit) async {
    emit(state.copyWith(signOutStatus: ProfileSignOutStatus.signingOut));
    try {
      await userRepository.logOut();
      // app_view now shows Sign in and disposes this bloc (decision AS).
    } catch (e) {
      log('[ProfileBloc] Error signing out: $e');
      if (!isClosed) emit(state.copyWith(signOutStatus: ProfileSignOutStatus.failed));
    }
  }
}
