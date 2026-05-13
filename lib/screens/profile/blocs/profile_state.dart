part of 'profile_bloc.dart';

class ProfileState extends Equatable {
  final String name;
  final String email;
  final String phone;
  final String dateOfBirth;
  final String primaryFacility;

  const ProfileState({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.dateOfBirth = '',
    this.primaryFacility = '',
  });

  ProfileState copyWith({
    String? name,
    String? email,
    String? phone,
    String? dateOfBirth,
    String? primaryFacility,
  }) {
    return ProfileState(
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      primaryFacility: primaryFacility ?? this.primaryFacility,
    );
  }

  @override
  List<Object> get props => [name, email, phone, dateOfBirth, primaryFacility];
}
