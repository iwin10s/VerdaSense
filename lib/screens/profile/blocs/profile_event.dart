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

/// Saves name, phone and date of birth (the Edit profile screen). Fields
/// left null keep their current value; the clinic fields are kept as loaded
/// (setUserData writes them back).
class ProfileUpdated extends ProfileEvent {
  final String? name;
  final String? email;
  final String? phone;
  final String? dateOfBirth;
  final String? clinicLocation;
  final String? clinicName;
  final String? clinicPhone;

  const ProfileUpdated({
    this.name,
    this.email,
    this.phone,
    this.dateOfBirth,
    this.clinicLocation,
    this.clinicName,
    this.clinicPhone,
  });

  @override
  List<Object?> get props => [name, email, phone, dateOfBirth, clinicLocation, clinicName, clinicPhone];
}

class ProfilePhotoUpdated extends ProfileEvent {
  final String path;

  const ProfilePhotoUpdated(this.path);

  @override
  List<Object?> get props => [path];
}

/// Signs out (the Profile tab's confirm dialog). app_view then shows Sign in
/// (decision AS).
class ProfileSignOutRequested extends ProfileEvent {
  const ProfileSignOutRequested();
}
