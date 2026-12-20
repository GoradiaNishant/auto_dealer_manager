import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../services/auth_service.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    AuthService? authService,
  })  : _authService = authService ?? AuthService(),
        super(const AuthState()) {
    on<AuthInitRequested>(_onInit);
    on<AuthUserChangedInternal>(_onUserChanged);
    on<AuthSignInRequested>(_onSignIn);
    on<AuthRegisterRequested>(_onRegister);
    on<AuthSendVerificationEmailRequested>(_onSendVerification);
    on<AuthRefreshUserRequested>(_onRefreshUser);
    on<AuthSendPasswordResetRequested>(_onPasswordReset);
    on<AuthSignOutRequested>(_onSignOut);
    on<AuthMessagesCleared>(_onClearMessages);
  }

  final AuthService _authService;
  StreamSubscription<AuthUserInfo?>? _authSub;

  @override
  Future<void> close() async {
    await _authSub?.cancel();
    return super.close();
  }

  Future<void> _onInit(
    AuthInitRequested event,
    Emitter<AuthState> emit,
  ) async {
    final available = _authService.isAvailable;
    var current = available ? _authService.currentUser : null;
    if (available && current != null && !current.emailVerified) {
      try {
        current = await _authService.reloadCurrentUser();
      } catch (_) {}
    }
    emit(state.copyWith(
      isAvailable: available,
      user: current,
      clearUser: current == null,
    ));

    if (available && _authSub == null) {
      _authSub = _authService.authStateChanges().listen((user) {
        add(AuthUserChangedInternal(user));
      });
    }
  }

  void _onUserChanged(
    AuthUserChangedInternal event,
    Emitter<AuthState> emit,
  ) {
    emit(state.copyWith(
      user: event.user,
      clearUser: event.user == null,
    ));
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(
      isBusy: true,
      clearErrorMessage: true,
      clearInfoMessage: true,
    ));
    try {
      final user = await _authService.signInWithEmailAndPassword(
        email: event.email,
        password: event.password,
      );
      emit(state.copyWith(
        isBusy: false,
        user: user,
        infoMessage: user.isVerifiedPasswordUser
            ? 'Signed in as verified user (${user.email}).'
            : 'Signed in, but your email (${user.email}) is not verified yet.',
      ));
    } catch (error) {
      emit(state.copyWith(
        isBusy: false,
        errorMessage: error.toString(),
      ));
    }
  }

  Future<void> _onRegister(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(
      isBusy: true,
      clearErrorMessage: true,
      clearInfoMessage: true,
    ));
    try {
      final user = await _authService.registerWithEmailAndPassword(
        email: event.email,
        password: event.password,
      );
      emit(state.copyWith(
        isBusy: false,
        user: user,
        infoMessage:
            'Account created! Verification email sent to ${user.email}. Verify your email to enable database updates.',
      ));
    } catch (error) {
      emit(state.copyWith(
        isBusy: false,
        errorMessage: error.toString(),
      ));
    }
  }

  Future<void> _onSendVerification(
    AuthSendVerificationEmailRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(
      isBusy: true,
      clearErrorMessage: true,
      clearInfoMessage: true,
    ));
    try {
      await _authService.sendEmailVerification();
      emit(state.copyWith(
        isBusy: false,
        infoMessage: 'Verification email sent. Check your inbox (and spam folder).',
      ));
    } catch (error) {
      emit(state.copyWith(
        isBusy: false,
        errorMessage: error.toString(),
      ));
    }
  }

  Future<void> _onRefreshUser(
    AuthRefreshUserRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(
      isBusy: true,
      clearErrorMessage: true,
      clearInfoMessage: true,
    ));
    try {
      final user = await _authService.reloadCurrentUser();
      emit(state.copyWith(
        isBusy: false,
        user: user,
        clearUser: user == null,
        infoMessage: user == null
            ? 'Not signed in.'
            : (user.isVerifiedPasswordUser
                ? 'Email verified! Database updates unlocked.'
                : 'Email still not verified. Please click the verification link in your email.'),
      ));
    } catch (error) {
      emit(state.copyWith(
        isBusy: false,
        errorMessage: error.toString(),
      ));
    }
  }

  Future<void> _onPasswordReset(
    AuthSendPasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(
      isBusy: true,
      clearErrorMessage: true,
      clearInfoMessage: true,
    ));
    try {
      await _authService.sendPasswordResetEmail(event.email);
      emit(state.copyWith(
        isBusy: false,
        infoMessage: 'Password reset link sent to ${event.email.trim()}.',
      ));
    } catch (error) {
      emit(state.copyWith(
        isBusy: false,
        errorMessage: error.toString(),
      ));
    }
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    await _authService.signOut();
    emit(AuthState(
      isAvailable: state.isAvailable,
      infoMessage: 'Signed out.',
    ));
  }

  void _onClearMessages(
    AuthMessagesCleared event,
    Emitter<AuthState> emit,
  ) {
    emit(state.copyWith(
      clearErrorMessage: true,
      clearInfoMessage: true,
    ));
  }
}
