import 'dart:io';
import 'models/models.dart';

abstract class UserRepository {
  Stream <MyUser?> get user;

  Stream<void> get onPasswordRecovery;

  Future<MyUser> signUp(MyUser myUser, String password);

  Future<void> setUserData(MyUser user);

  Future<void> signIn(String email, String password);

  Future<void> resetPassword(String email);

  Future<void> updatePassword(String newPassword);

  Future<void> logOut();

  Future<String> uploadProfilePhoto(File file, String userId);
}