class MyUserEntity{
  String userId;
  String email;
  String name;
  String? profileImageUrl;
  String? phone;
  String? dateOfBirth;
  String? clinicLocation;
  String? clinicName;
  String? clinicPhone;

  MyUserEntity({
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


  Map<String, Object?> toDocument(){
    return {
      'user_id': userId,
      'email': email,
      'name': name,
      'profile_image_url': profileImageUrl,
      'phone_number': phone,
      'date_of_birth': dateOfBirth,
      'clinic_location': clinicLocation,
      'clinic_name': clinicName,
      'clinic_phone': clinicPhone,
    };
  }

  static MyUserEntity fromDocument(Map<String, dynamic> doc) {
    return MyUserEntity(
      userId: doc['user_id'],
      email: doc['email'],
      name: doc['name'],
      profileImageUrl: doc['profile_image_url'],
      phone: doc['phone_number'],
      dateOfBirth: doc['date_of_birth'],
      clinicLocation: doc['clinic_location'],
      clinicName: doc['clinic_name'],
      clinicPhone: doc['clinic_phone'],
    );
  }
}