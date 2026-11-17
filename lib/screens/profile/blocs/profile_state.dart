part of 'profile_bloc.dart';

/// Saving name / phone / date of birth.
enum ProfileSaveStatus { idle, saving, saved, failed }

/// Uploading a new photo.
enum ProfilePhotoStatus { idle, uploading, failed }

/// Signing out.
enum ProfileSignOutStatus { idle, signingOut, failed }

class ProfileState extends Equatable {
  final String userId;
  final String name;
  final String email;
  final String phone;
  final String dateOfBirth;
  final String clinicLocation;
  final String clinicName;
  final String clinicPhone;
  final String? profileImageUrl;
  final String? localImagePath;
  final ProfileSaveStatus saveStatus;
  final ProfilePhotoStatus photoStatus;
  final ProfileSignOutStatus signOutStatus;

  /// Name and phone are needed to book (Book's banner sends people here).
  bool get missingBookingDetails => name.trim().isEmpty || phone.trim().isEmpty;

  const ProfileState({
    this.userId = '',
    this.name = '',
    this.email = '',
    this.phone = '',
    this.dateOfBirth = '',
    this.clinicLocation = '',
    this.clinicName = '',
    this.clinicPhone = '',
    this.profileImageUrl,
    this.localImagePath,
    this.saveStatus = ProfileSaveStatus.idle,
    this.photoStatus = ProfilePhotoStatus.idle,
    this.signOutStatus = ProfileSignOutStatus.idle,
  });

  ProfileState copyWith({
    String? userId,
    String? name,
    String? email,
    String? phone,
    String? dateOfBirth,
    String? clinicLocation,
    String? clinicName,
    String? clinicPhone,
    String? profileImageUrl,
    bool clearProfileImageUrl = false,
    String? localImagePath,
    bool clearLocalPath = false,
    ProfileSaveStatus? saveStatus,
    ProfilePhotoStatus? photoStatus,
    ProfileSignOutStatus? signOutStatus,
  }) {
    return ProfileState(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      clinicLocation: clinicLocation ?? this.clinicLocation,
      clinicName: clinicName ?? this.clinicName,
      clinicPhone: clinicPhone ?? this.clinicPhone,
      profileImageUrl: clearProfileImageUrl ? null : (profileImageUrl ?? this.profileImageUrl),
      localImagePath: clearLocalPath ? null : (localImagePath ?? this.localImagePath),
      saveStatus: saveStatus ?? this.saveStatus,
      photoStatus: photoStatus ?? this.photoStatus,
      signOutStatus: signOutStatus ?? this.signOutStatus,
    );
  }

  @override
  List<Object?> get props => [
        userId, name, email, phone, dateOfBirth, clinicLocation, clinicName, clinicPhone, //
        profileImageUrl, localImagePath, saveStatus, photoStatus, signOutStatus,
      ];
}
