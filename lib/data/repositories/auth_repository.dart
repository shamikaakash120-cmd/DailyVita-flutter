import 'package:firebase_auth/firebase_auth.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/error_mapper.dart';
import '../../core/errors/result.dart';
import '../../core/utils/app_logger.dart';
import 'goals_repository.dart';

/// Repository managing Firebase Authentication and auth lifecycle side effects.
class AuthRepository {
  AuthRepository(
    this._firebaseAuth,
    this._goalsRepository, {
    this._onLogout,
  });

  static const Duration _remoteTimeout = Duration(seconds: 15);

  final FirebaseAuth _firebaseAuth;
  final GoalsRepository _goalsRepository;
  final Future<void> Function()? _onLogout;

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;

  Future<Result<User>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(_remoteTimeout);
      final user = credential.user;
      if (user == null) {
        return const Failure(
          AuthFailure('Registration completed, but no user was returned.'),
        );
      }

      await user.updateDisplayName(name.trim()).timeout(_remoteTimeout);
      await user.reload().timeout(_remoteTimeout);

      // Seed default daily goals locally (pending) so they sync immediately.
      await _goalsRepository.saveGoals(
        userId: user.uid,
        calorieGoal: 2000,
        waterGoal: 8,
        sleepGoal: 8.0,
      );

      return Success(_firebaseAuth.currentUser ?? user);
    } catch (error, stack) {
      final failure = ErrorMapper.map(error, stack);
      AppLogger.instance.warning('AuthRepository.register', failure.message);
      return Failure(failure);
    }
  }

  Future<Result<User>> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth
          .signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(_remoteTimeout);
      final user = credential.user;
      if (user == null) {
        return const Failure(
          AuthFailure('Unable to sign in right now. Please try again.'),
        );
      }
      return Success(user);
    } catch (error, stack) {
      final failure = ErrorMapper.map(error, stack);
      AppLogger.instance.warning('AuthRepository.login', failure.message);
      return Failure(failure);
    }
  }

  Future<Result<void>> sendPasswordReset(String email) async {
    try {
      await _firebaseAuth
          .sendPasswordResetEmail(email: email.trim())
          .timeout(_remoteTimeout);
      return const Success(null);
    } catch (error, stack) {
      final failure = ErrorMapper.map(error, stack);
      AppLogger.instance.warning('AuthRepository.reset', failure.message);
      return Failure(failure);
    }
  }

  Future<Result<User>> updateDisplayName(String name) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        return const Failure(
          AuthFailure('You need to be signed in to update your name.'),
        );
      }
      await user.updateDisplayName(name.trim()).timeout(_remoteTimeout);
      await user.reload().timeout(_remoteTimeout);
      return Success(_firebaseAuth.currentUser ?? user);
    } catch (error, stack) {
      final failure = ErrorMapper.map(error, stack);
      AppLogger.instance.warning('AuthRepository.updateName', failure.message);
      return Failure(failure);
    }
  }

  /// Stops active sync listeners while preserving local offline Drift data.
  Future<Result<void>> logout() async {
    try {
      if (_onLogout != null) {
        await _onLogout();
      }
      await _firebaseAuth.signOut().timeout(_remoteTimeout);
      return const Success(null);
    } catch (error, stack) {
      final failure = ErrorMapper.map(error, stack);
      AppLogger.instance.warning('AuthRepository.logout', failure.message);
      return Failure(failure);
    }
  }

  static String mapFirebaseErrorCode(String code) =>
      ErrorMapper.map(FirebaseAuthException(code: code)).message;
}
