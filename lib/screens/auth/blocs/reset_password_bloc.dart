import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:user_repository/user_repository.dart';

// Events
sealed class ResetPasswordEvent extends Equatable {
  const ResetPasswordEvent();
  @override
  List<Object> get props => [];
}

class ResetPasswordRequired extends ResetPasswordEvent {
  final String newPassword;
  const ResetPasswordRequired(this.newPassword);
  @override
  List<Object> get props => [newPassword];
}

// States
sealed class ResetPasswordState extends Equatable {
  const ResetPasswordState();
  @override
  List<Object> get props => [];
}

final class ResetPasswordInitial extends ResetPasswordState {}
final class ResetPasswordProcess extends ResetPasswordState {}
final class ResetPasswordSuccess extends ResetPasswordState {}
final class ResetPasswordFailure extends ResetPasswordState {
  final String message;
  const ResetPasswordFailure(this.message);
  @override
  List<Object> get props => [message];
}

// Bloc
class ResetPasswordBloc extends Bloc<ResetPasswordEvent, ResetPasswordState> {
  final UserRepository _userRepository;

  ResetPasswordBloc(this._userRepository) : super(ResetPasswordInitial()) {
    on<ResetPasswordRequired>((event, emit) async {
      emit(ResetPasswordProcess());
      try {
        await _userRepository.updatePassword(event.newPassword);
        // Log out so the user has to sign in with their new password
        await _userRepository.logOut();
        emit(ResetPasswordSuccess());
      } catch (e) {
        emit(ResetPasswordFailure(e.toString()));
      }
    });
  }
}
