import 'package:equatable/equatable.dart';

import '../../services/auth_service.dart';

class AuthState extends Equatable {
  const AuthState({
    this.user,
    this.isAvailable = false,
    this.isBusy = false,
    this.infoMessage,
    this.errorMessage,
  });

  final AuthUserInfo? user;
  final bool isAvailable;
  final bool isBusy;
  final String? infoMessage;
  final String? errorMessage;

  bool get isSignedIn => user != null;

  bool get canWriteDatabase => user != null && user!.isVerifiedPasswordUser;

  bool get isSignedInButUnverified => user != null && !user!.emailVerified;

  AuthState copyWith({
    AuthUserInfo? user,
    bool clearUser = false,
    bool? isAvailable,
    bool? isBusy,
    String? infoMessage,
    bool clearInfoMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isAvailable: isAvailable ?? this.isAvailable,
      isBusy: isBusy ?? this.isBusy,
      infoMessage: clearInfoMessage ? null : (infoMessage ?? this.infoMessage),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        user,
        isAvailable,
        isBusy,
        infoMessage,
        errorMessage,
      ];
}
