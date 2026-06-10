import '../entities/entities.dart';

class MyUser{
  String userId;
  String email;
  String name;
  String? profileImageUrl;
  String? phone;
  String? dateOfBirth;
  String? clinicLocation;
  String? clinicName;
  String? clinicPhone;

  MyUser({
    required this.userId,
    required this.email,
    required this.name,
    this.profileImageUrl,
    this.phone,
    this.dateOfBirth,
    this.clinicLocation,
    this.clinicName,
    this.clinicPhone,
  });

  static final empty = MyUser(
    userId: '',
    email: '',
    name: '',
  );
  
  MyUserEntity toEntity() {
    return MyUserEntity(
      userId: userId,
      email: email,
      name: name,
      profileImageUrl: profileImageUrl,
      phone: phone,
      dateOfBirth: dateOfBirth,
      clinicLocation: clinicLocation,
      clinicName: clinicName,
      clinicPhone: clinicPhone,
    );
  }

  static MyUser fromEntity(MyUserEntity entity) {
    return MyUser(
      userId: entity.userId,
      email: entity.email,
      name: entity.name,
      profileImageUrl: entity.profileImageUrl,
      phone: entity.phone,
      dateOfBirth: entity.dateOfBirth,
      clinicLocation: entity.clinicLocation,
      clinicName: entity.clinicName,
      clinicPhone: entity.clinicPhone,
    );
  }

  @override
  String toString() {
    return 'MyUser: $userId, $email, $name';
  }
}