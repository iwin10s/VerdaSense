part of 'authentication_bloc.dart';

enum AuthenticationStatus { authenticated, unauthenticated, unknown, passwordRecovery }

class AuthenticationState extends Equatable {
  const AuthenticationState._({
    this.status = AuthenticationStatus.unknown,
    this.user 
  });

  final AuthenticationStatus status;
  final MyUser? user;

  // Initial "unknown" auth state (before we know if user is logged in)
  const AuthenticationState.unknown() : this._();

  const AuthenticationState.authenticated(MyUser myUser) :
    this._(status: AuthenticationStatus.authenticated, user: myUser);

  const AuthenticationState.unauthenticated():
    this._(status: AuthenticationStatus.unauthenticated);

  const AuthenticationState.passwordRecovery():
    this._(status: AuthenticationStatus.passwordRecovery);

  @override
  List<Object?> get props => [status, user];
}
