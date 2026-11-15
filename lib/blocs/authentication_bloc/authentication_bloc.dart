import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:user_repository/user_repository.dart';

part 'authentication_event.dart';
part 'authentication_state.dart';

class AuthenticationBloc extends Bloc<AuthenticationEvent, AuthenticationState> {

  final UserRepository userRepository;

  /// Called when a signed-in (or password-recovery) session ends: sign-out,
  /// password reset or an expired session. The app passes
  /// `clearCachedImages`; null in tests.
  final Future<void> Function()? onSignedOut;
  late final StreamSubscription<MyUser?> _userSubscription;
  late final StreamSubscription<void> _recoverySubscription;


  AuthenticationBloc({
    required this.userRepository,
    this.onSignedOut,
  }) : super(const AuthenticationState.unknown()) {
    _userSubscription = userRepository.user.listen((user) {
      add(AuthenticationUserChanged(user));
    });

    _recoverySubscription = userRepository.onPasswordRecovery.listen((_) {
      add(AuthenticationPasswordRecoveryRequested());
    });

    on<AuthenticationUserChanged>((event, emit) {
      if (event.user != MyUser.empty) {
        // If we are currently in password recovery mode, don't switch to 'authenticated' yet
        // so the user stays on the Reset Password screen.
        if (state.status != AuthenticationStatus.passwordRecovery) {
          emit(AuthenticationState.authenticated(event.user!));
        }
      } else {
        final hadSession = state.status == AuthenticationStatus.authenticated ||
            state.status == AuthenticationStatus.passwordRecovery;
        emit(const AuthenticationState.unauthenticated());
        if (hadSession) {
          // Not awaited: the sign-in screen shows straight away.
          unawaited(onSignedOut?.call().catchError((Object _) {}));
        }
      }
    });

    on<AuthenticationPasswordRecoveryRequested>((event, emit) {
      emit(const AuthenticationState.passwordRecovery());
    });
  }

  @override
  Future<void> close() {
    _userSubscription.cancel();
    _recoverySubscription.cancel();
    return super.close();
  }
}
