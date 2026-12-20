import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

class AuthActionException implements Exception {
  const AuthActionException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthUserInfo extends Equatable {
  const AuthUserInfo({
    required this.uid,
    required this.email,
    required this.emailVerified,
    required this.isPasswordProvider,
  });

  final String uid;
  final String email;
  final bool emailVerified;
  final bool isPasswordProvider;

  bool get isVerifiedPasswordUser => emailVerified && isPasswordProvider;

  @override
  List<Object?> get props => [uid, email, emailVerified, isPasswordProvider];
}

class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
    bool? available,
  })  : _customAuth = firebaseAuth,
        _explicitAvailable = available;

  final FirebaseAuth? _customAuth;
  final bool? _explicitAvailable;

  bool get isAvailable {
    if (_explicitAvailable != null) return _explicitAvailable;
    if (_customAuth != null) return true;
    return DefaultFirebaseOptions.isSupportedPlatform &&
        Firebase.apps.isNotEmpty;
  }

  FirebaseAuth get _auth => _customAuth ?? FirebaseAuth.instance;

  AuthUserInfo? get currentUser {
    if (!isAvailable) return null;
    return _mapUser(_auth.currentUser);
  }

  Stream<AuthUserInfo?> authStateChanges() {
    if (!isAvailable) return const Stream.empty();
    return _auth.userChanges().map(_mapUser);
  }

  Future<AuthUserInfo?> reloadCurrentUser() async {
    if (!isAvailable) return null;
    final user = _auth.currentUser;
    if (user == null) return null;
    await user.reload();
    await _auth.currentUser?.getIdToken(true);
    return _mapUser(_auth.currentUser);
  }

  Future<AuthUserInfo> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _ensureAvailable();
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await cred.user?.reload();
      await _auth.currentUser?.getIdToken(true);
      final mapped = _mapUser(_auth.currentUser ?? cred.user);
      if (mapped == null) {
        throw const AuthActionException('Sign in failed. Please try again.');
      }
      return mapped;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(_friendlyAuthError(e));
    }
  }

  Future<AuthUserInfo> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _ensureAvailable();
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
      }
      final mapped = _mapUser(_auth.currentUser ?? user);
      if (mapped == null) {
        throw const AuthActionException('Registration failed. Please try again.');
      }
      return mapped;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(_friendlyAuthError(e));
    }
  }

  Future<void> sendEmailVerification() async {
    _ensureAvailable();
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthActionException('Sign in first to send a verification email.');
    }
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(_friendlyAuthError(e));
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    _ensureAvailable();
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(_friendlyAuthError(e));
    }
  }

  Future<void> signOut() async {
    if (!isAvailable) return;
    await _auth.signOut();
  }

  void _ensureAvailable() {
    if (!isAvailable) {
      throw const AuthActionException(
        'Firebase Authentication is unavailable on this platform or offline.',
      );
    }
  }

  static AuthUserInfo? _mapUser(User? user) {
    if (user == null) return null;
    final hasPassword = user.providerData.any(
      (info) => info.providerId == 'password',
    );
    return AuthUserInfo(
      uid: user.uid,
      email: user.email ?? '',
      emailVerified: user.emailVerified,
      isPasswordProvider: hasPassword,
    );
  }

  static String _friendlyAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' =>
        'Invalid email or password.',
      'invalid-email' => 'Please enter a valid email address.',
      'user-disabled' => 'This account has been disabled.',
      'email-already-in-use' =>
        'An account with this email already exists. Please sign in.',
      'weak-password' =>
        'Password is too weak. Use at least 6 characters.',
      'too-many-requests' =>
        'Too many attempts. Please wait a moment and try again.',
      'network-request-failed' =>
        'Network error. Check your internet connection.',
      _ => e.message ?? 'Authentication failed (${e.code}).',
    };
  }
}
