import 'package:equatable/equatable.dart';
import '../../services/auth_service.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthInitRequested extends AuthEvent {
  const AuthInitRequested();
}

class AuthSignInRequested extends AuthEvent {
  const AuthSignInRequested({
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

class AuthSendVerificationEmailRequested extends AuthEvent {
  const AuthSendVerificationEmailRequested();
}

class AuthRefreshUserRequested extends AuthEvent {
  const AuthRefreshUserRequested();
}

class AuthSendPasswordResetRequested extends AuthEvent {
  const AuthSendPasswordResetRequested(this.email);

  final String email;

  @override
  List<Object?> get props => [email];
}

class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

class AuthUserChangedInternal extends AuthEvent {
  const AuthUserChangedInternal(this.user);

  final AuthUserInfo? user;

  @override
  List<Object?> get props => [user];
}

class AuthMessagesCleared extends AuthEvent {
  const AuthMessagesCleared();
}
