import 'package:flutter_test/flutter_test.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';

import '../screens/auth/auth_test_harness.dart';

void main() {
  late FakeUserRepository users;
  late AuthenticationBloc bloc;
  late int cleared;

  setUp(() {
    users = FakeUserRepository();
    cleared = 0;
    bloc = AuthenticationBloc(
      userRepository: users,
      onSignedOut: () async => cleared++,
    );
  });

  tearDown(() => bloc.close());

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  test('signing out of a session clears the image caches once', () async {
    users.emitUser(MyUser(userId: 'u1', email: 'a@example.com', name: 'A'));
    await flush();
    expect(bloc.state.status, AuthenticationStatus.authenticated);

    users.emitUser(MyUser.empty);
    await flush();
    expect(bloc.state.status, AuthenticationStatus.unauthenticated);
    expect(cleared, 1);

    users.emitUser(MyUser.empty);
    await flush();
    expect(cleared, 1, reason: 'already signed out');
  });

  test('starting the app signed out does not clear anything', () async {
    users.emitUser(MyUser.empty);
    await flush();
    expect(bloc.state.status, AuthenticationStatus.unauthenticated);
    expect(cleared, 0);
  });

  test('a failing cleanup never breaks sign-out', () async {
    final failing = AuthenticationBloc(
      userRepository: users,
      onSignedOut: () async => throw Exception('disk'),
    );
    addTearDown(failing.close);
    users.emitUser(MyUser(userId: 'u1', email: 'a@example.com', name: 'A'));
    await flush();
    users.emitUser(MyUser.empty);
    await flush();
    expect(failing.state.status, AuthenticationStatus.unauthenticated);
  });
}
