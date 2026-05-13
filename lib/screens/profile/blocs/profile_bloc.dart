import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:user_repository/user_repository.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc() : super(const ProfileState()) {
    on<ProfileStarted>(_onProfileStarted);
    on<ProfileUpdated>(_onProfileUpdated);
  }

  void _onProfileStarted(ProfileStarted event, Emitter<ProfileState> emit) {
    emit(state.copyWith(
      name: event.user.name.isNotEmpty ? event.user.name : 'Wing Teng',
      email: event.user.email.isNotEmpty ? event.user.email : 'wing.teng@hospital.com',
      phone: '+60 12-345 6789', // Mock value
      dateOfBirth: '15 May 1988', // Mock value
      primaryFacility: 'Central General Hospital\nWound Healing Center, Level 4', // Mock value
    ));
  }

  void _onProfileUpdated(ProfileUpdated event, Emitter<ProfileState> emit) {
    emit(state.copyWith(
      name: event.name,
      email: event.email,
      phone: event.phone,
      dateOfBirth: event.dateOfBirth,
      primaryFacility: event.primaryFacility,
    ));
  }
}
