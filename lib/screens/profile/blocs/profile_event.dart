part of 'profile_bloc.dart';

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

class ProfileStarted extends ProfileEvent {
  final MyUser user;
  
  const ProfileStarted(this.user);

  @override
  List<Object?> get props => [user];
}

class ProfileUpdated extends ProfileEvent {
  final String? name;
  final String? email;
  final String? phone;
  final String? dateOfBirth;
  final String? primaryFacility;

  const ProfileUpdated({
    this.name,
    this.email,
    this.phone,
    this.dateOfBirth,
    this.primaryFacility,
  });

  @override
  List<Object?> get props => [name, email, phone, dateOfBirth, primaryFacility];
}
