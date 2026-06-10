part of 'profile_bloc.dart';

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
    );
  }

  @override
  List<Object?> get props => [userId, name, email, phone, dateOfBirth, clinicLocation, clinicName, clinicPhone, profileImageUrl, localImagePath];
}
