import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_theme.dart';

/// In-memory UserRepository for the auth screen tests. Never signs anyone in
/// (the user stream stays signed out), so screens never navigate to AppShell.
class FakeUserRepository implements UserRepository {
  final _user = StreamController<MyUser?>.broadcast();

  Object? signInError;
  Object? signUpError;
  Object? resetError;
  Object? updateError;

  /// When set, resetPassword waits for it (to observe the loading state).
  Completer<void>? resetGate;

  final signInCalls = <(String, String)>[];
  final signUpCalls = <(MyUser, String)>[];
  final resetCalls = <String>[];
  final updateCalls = <String>[];

  /// Pushes a user to the stream (e.g. to sign in for shell tests).
  void emitUser(MyUser? user) => _user.add(user);

  @override
  Stream<MyUser?> get user => _user.stream;

  @override
  Stream<void> get onPasswordRecovery => const Stream.empty();

  @override
  Future<void> signIn(String email, String password) async {
    signInCalls.add((email, password));
    if (signInError != null) throw signInError!;
  }

  @override
  Future<MyUser> signUp(MyUser myUser, String password) async {
    signUpCalls.add((myUser, password));
    if (signUpError != null) throw signUpError!;
    return myUser;
  }

  /// Every saved user (Profile), and an error to throw instead.
  final setUserDataCalls = <MyUser>[];
  Object? setUserDataError;

  @override
  Future<void> setUserData(MyUser user) async {
    if (setUserDataError != null) throw setUserDataError!;
    setUserDataCalls.add(user);
  }

  @override
  Future<void> resetPassword(String email) async {
    resetCalls.add(email);
    if (resetGate != null) await resetGate!.future;
    if (resetError != null) throw resetError!;
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    updateCalls.add(newPassword);
    if (updateError != null) throw updateError!;
  }

  int logOutCalls = 0;
  Object? logOutError;

  /// Signing out ends the session: the user stream emits the empty user,
  /// as Supabase's signedOut event does.
  @override
  Future<void> logOut() async {
    logOutCalls++;
    if (logOutError != null) throw logOutError!;
    _user.add(MyUser.empty);
  }

  /// Storage path returned by uploadProfilePhoto, or an error to throw.
  String uploadedPhotoPath = 'u1/profile_u1.jpg';
  Object? uploadError;

  @override
  Future<String> uploadProfilePhoto(File file, String userId) async {
    if (uploadError != null) throw uploadError!;
    return uploadedPhotoPath;
  }
}

/// Pumps [home] in the app theme with an AuthenticationBloc above the
/// Navigator (as in app_view), on a phone-sized surface.
Future<void> pumpAuth(
  WidgetTester tester,
  FakeUserRepository repo,
  Widget home, {
  double width = 393,
  double height = 852,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    BlocProvider(
      create: (_) => AuthenticationBloc(userRepository: repo),
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pump();
}

/// The editable text inside the AppTextField labelled [label].
Finder fieldLabelled(String label) => find.descendant(
      of: find.widgetWithText(AppTextField, label),
      matching: find.byType(EditableText),
    );

/// AppButton by its label (a loading button renders the spinner inline, so
/// its text isn't exactly the label).
Finder buttonLabelled(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

/// Whether TextInput.finishAutofillContext was sent to the platform.
bool finishedAutofill(WidgetTester tester) =>
    tester.testTextInput.log.any((c) => c.method == 'TextInput.finishAutofillContext');

/// Records screen-reader announcements.
List<String> recordAnnouncements(WidgetTester tester) {
  final messages = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
    SystemChannels.accessibility,
    (message) async {
      final map = message as Map<dynamic, dynamic>;
      if (map['type'] == 'announce') messages.add((map['data'] as Map)['message'] as String);
      return null;
    },
  );
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, null));
  return messages;
}
