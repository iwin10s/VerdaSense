import 'dart:developer';
import 'dart:io';

import 'package:rxdart/rxdart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:user_repository/user_repository.dart';

class SupabaseUsersRepo implements UserRepository{
  final SupabaseClient _supabase;
  final BehaviorSubject<MyUser?> _userSubject = BehaviorSubject<MyUser?>();

  SupabaseUsersRepo(this._supabase) {
    // Eagerly load the current session user so the BehaviorSubject
    // has a value before AuthenticationBloc subscribes.
    _loadCurrentUser();

    // Listen for future auth state changes (sign-in, sign-out, token refresh).
    _supabase.auth.onAuthStateChange.listen((event) async {
      log('[SupabaseUsersRepo] Auth state change: ${event.event}');
      await _loadCurrentUser();
    });
  }

  Future<void> _loadCurrentUser() async {
    final session = _supabase.auth.currentSession;
    if (session == null) {
      _userSubject.add(MyUser.empty);
      return;
    }

    final userId = session.user.id;
    log('[SupabaseUsersRepo] Auth active for $userId. Fetching profile...');

    try {
      final response = await _supabase.from('users').select().eq('user_id', userId).maybeSingle();
      if (response == null) {
        _userSubject.add(MyUser.empty);
        return;
      }

      final mappedUser = await _mapDocumentToUser(response);
      log('[SupabaseUsersRepo] Loaded user: ${mappedUser.name}, profileUrl: ${mappedUser.profileImageUrl}');
      _userSubject.add(mappedUser);
    } catch (e) {
      log('[SupabaseUsersRepo] Error fetching user profile: $e');
      _userSubject.add(MyUser.empty);
    }
  }
  
  @override
  Future<void> signIn(String email, String password) async {
    try{
      await _supabase.auth.signInWithPassword(email: email, password: password);
    } catch (e) {
      log('[SupabaseUsersRepo] SignIn error: $e');
      rethrow;
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _supabase.auth.resetPasswordForEmail(email);
    } catch (e) {
      log('[SupabaseUsersRepo] Reset password error: $e');
      rethrow;
    }
  }


  @override
  Future<void> updatePassword(String newPassword) async {
    try {
      await _supabase.auth.updateUser(UserAttributes(password: newPassword));
    } catch (e) {
      log('[SupabaseUsersRepo] Update password error: $e');
      rethrow;
    }
  }


  @override
  Future<void> logOut() async {
    await _supabase.auth.signOut();
  }
  
  
  String? _extractStoragePath(String? urlOrPath) {
    if (urlOrPath == null) return null;
    if (!urlOrPath.startsWith('http')) {
      return urlOrPath; // Already a relative path
    }

    // Parse the relative path from the signed or public URL
    // e.g. https://.../profile-picture/userId/profile_userId.jpg?token=...
    const bucketMarker = '/profile-picture/';
    final markerIndex = urlOrPath.indexOf(bucketMarker);
    if (markerIndex == -1) {
      return urlOrPath; // Default fallback (e.g. gravatar or external avatar)
    }

    var path = urlOrPath.substring(markerIndex + bucketMarker.length);
    final questionMarkIndex = path.indexOf('?');
    if (questionMarkIndex != -1) {
      path = path.substring(0, questionMarkIndex);
    }
    return path;
  }

  @override
  Future<void> setUserData(MyUser user) async {
    // With email confirmation on, sign-up returns no session. The profile
    // row is created by the on_auth_user_created trigger, and RLS rejects
    // writes without a session, so skip the upsert. The row is loaded on the
    // first sign-in. Also stops a signed-out user being emitted as signed in.
    if (_supabase.auth.currentSession == null) {
      log('[SupabaseUsersRepo] No session; skipping user upsert (row created by trigger).');
      return;
    }
    try {
      final storagePath = _extractStoragePath(user.profileImageUrl);
      log('[SupabaseUsersRepo] Attempting to upsert user data: ${user.userId}, profileImageUrl path: $storagePath');
      
      await _supabase.from('users').upsert(
        {
          'user_id': user.userId,
          'email': user.email,
          'name': user.name,
          'profile_image_url': storagePath,
          'phone_number': user.phone,
          'date_of_birth': user.dateOfBirth,
          'clinic_location': user.clinicLocation,
        }
      );
      log('[SupabaseUsersRepo] Successfully upserted user data');

      final updatedUser = await _mapDocumentToUser({
        'user_id': user.userId,
        'email': user.email,
        'name': user.name,
        'profile_image_url': storagePath,
        'phone_number': user.phone,
        'date_of_birth': user.dateOfBirth,
        'clinic_location': user.clinicLocation,
      });
      _userSubject.add(updatedUser);
    } catch (e) {
      log('[SupabaseUsersRepo] Set user data error: $e');
      rethrow;
    }
  }
  
  @override
  Future<MyUser> signUp(MyUser myUser, String password) async{
    try{
      final response = await _supabase.auth.signUp(
        email: myUser.email,
        password: password,
        data: {
          'name': myUser.name,
        },
      );

      final userId = response.user?.id;
      if (userId == null) {
        throw Exception('Sign up failed.');
      }

      myUser.userId = userId;
      await setUserData(myUser); 
      return myUser;
    } catch (e) {
      log('[SupabaseUsersRepo] SignUp error: $e');
      rethrow;
    }
  } 
  
  @override
  Stream<void> get onPasswordRecovery {
    return _supabase.auth.onAuthStateChange
        .where((event) => event.event == AuthChangeEvent.passwordRecovery)
        .map((_) => null);
  }

  @override
  Stream<MyUser?> get user => _userSubject.stream;

  Future<MyUser> _mapDocumentToUser(Map<String, dynamic> doc) async {
    final entity = MyUserEntity.fromDocument(doc);
    
    if (entity.profileImageUrl != null && !entity.profileImageUrl!.startsWith('http')) {
       try {
         final signedUrl = await _supabase.storage
             .from('profile-picture')
             .createSignedUrl(entity.profileImageUrl!, 60 * 60 * 24 * 7);
         entity.profileImageUrl = signedUrl;
       } catch (e) {
         log('[SupabaseUsersRepo] Error signing profile URL: $e');
       }
    }
    
    return MyUser.fromEntity(entity);
  }

  @override
  Future<String> uploadProfilePhoto(File file, String userId) async {
    try {
      final fileExtension = file.path.split('.').last;
      final fileName = 'profile_$userId.$fileExtension';
      final path = '$userId/$fileName';

      log('[SupabaseUsersRepo] Uploading photo to profile-picture/$path');
      await _supabase.storage.from('profile-picture').upload(
            path,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      log('[SupabaseUsersRepo] Photo uploaded successfully');

      return path;
    } catch (e) {
      log('[SupabaseUsersRepo] Upload profile photo error: $e');
      rethrow;
    }
  }
}