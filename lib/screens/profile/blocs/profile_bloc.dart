import 'dart:io';
import 'dart:developer';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:user_repository/user_repository.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final UserRepository userRepository;

  ProfileBloc({required this.userRepository}) : super(const ProfileState()) {
    on<ProfileStarted>(_onProfileStarted);
    on<ProfileUpdated>(_onProfileUpdated);
    on<ProfilePhotoUpdated>(_onProfilePhotoUpdated);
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

  Future<void> _onProfileUpdated(ProfileUpdated event, Emitter<ProfileState> emit) async {
    final updatedState = state.copyWith(
      name: event.name,
      email: event.email,
      phone: event.phone,
      dateOfBirth: event.dateOfBirth,
      clinicLocation: event.clinicLocation,
      clinicName: event.clinicName,
      clinicPhone: event.clinicPhone,
    );
    
    emit(updatedState);

    try {
      if (updatedState.userId.isEmpty) {
        log('[ProfileBloc] Error: Cannot save, userId is empty');
        return;
      }

      final user = MyUser(
        userId: updatedState.userId,
        email: updatedState.email,
        name: updatedState.name,
        profileImageUrl: updatedState.profileImageUrl,
        phone: updatedState.phone,
        dateOfBirth: updatedState.dateOfBirth,
        clinicLocation: updatedState.clinicLocation,
        clinicName: updatedState.clinicName,
        clinicPhone: updatedState.clinicPhone,
      );
      
      log('[ProfileBloc] Saving user details to repository...');
      await userRepository.setUserData(user);
      log('[ProfileBloc] Successfully saved profile details');
    } catch (e) {
      log('[ProfileBloc] Error persisting profile update: $e');
    }
  }

  Future<void> _onProfilePhotoUpdated(ProfilePhotoUpdated event, Emitter<ProfileState> emit) async {
    log('[ProfileBloc] New photo selected: ${event.path}');
    emit(state.copyWith(localImagePath: event.path));

    try {
      if (state.userId.isEmpty) {
        log('[ProfileBloc] Error: Cannot upload photo, userId is empty');
        return;
      }

      log('[ProfileBloc] Uploading photo to storage...');
      final storagePath = await userRepository.uploadProfilePhoto(File(event.path), state.userId);
      
      final updatedUser = MyUser(
        userId: state.userId,
        email: state.email,
        name: state.name,
        profileImageUrl: storagePath,
        phone: state.phone,
        dateOfBirth: state.dateOfBirth,
        clinicLocation: state.clinicLocation,
        clinicName: state.clinicName,
        clinicPhone: state.clinicPhone,
      );
      
      log('[ProfileBloc] Updating database with new photo path...');
      await userRepository.setUserData(updatedUser);
      log('[ProfileBloc] Profile photo process complete');
    } catch (e) {
      log('[ProfileBloc] Error uploading profile photo: $e');
    }
  }
}
