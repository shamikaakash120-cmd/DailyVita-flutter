import 'package:firebase_auth/firebase_auth.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import 'goals_repository.dart';

/// Repository managing Firebase Authentication and auth lifecycle side effects.
class AuthRepository {
  AuthRepository(
    this._firebaseAuth,
    this._goalsRepository, {
    this._onLogout,
  });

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
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        return const Failure(
          AuthException('Registration completed, but no user was returned.'),
        );
      }

      await user.updateDisplayName(name.trim());
      await user.reload();

      // Seed default daily goals locally (pending) so they sync immediately.
      await _goalsRepository.saveGoals(
        userId: user.uid,
        calorieGoal: 2000,
        waterGoal: 8,
        sleepGoal: 8.0,
      );

      return Success(_firebaseAuth.currentUser ?? user);
    } on FirebaseAuthException catch (error) {
      return Failure(AuthException(_mapAuthError(error.code), error));
    } catch (error) {
      return Failure(
        AuthException('Unable to create your account right now.', error),
      );
    }
  }

  Future<Result<User>> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        return const Failure(
          AuthException('Unable to sign in right now. Please try again.'),
        );
      }
      return Success(user);
    } on FirebaseAuthException catch (error) {
      return Failure(AuthException(_mapAuthError(error.code), error));
    } catch (error) {
      return Failure(
        AuthException('Unable to sign in right now. Please try again.', error),
      );
    }
  }

  Future<Result<void>> sendPasswordReset(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
      return const Success(null);
    } on FirebaseAuthException catch (error) {
      return Failure(AuthException(_mapAuthError(error.code), error));
    } catch (error) {
      return Failure(
        AuthException('Unable to send password reset email right now.', error),
      );
    }
  }

  Future<Result<User>> updateDisplayName(String name) async {
    try {
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        return const Failure(
          AuthException('You need to be signed in to update your name.'),
        );
      }
      await user.updateDisplayName(name.trim());
      await user.reload();
      return Success(_firebaseAuth.currentUser ?? user);
    } on FirebaseAuthException catch (error) {
      return Failure(AuthException(_mapAuthError(error.code), error));
    } catch (error) {
      return Failure(
        AuthException('Unable to update display name right now.', error),
      );
    }
  }

  /// Stops active sync listeners while preserving local offline Drift data.
  Future<Result<void>> logout() async {
    try {
      if (_onLogout != null) {
        await _onLogout();
      }
      await _firebaseAuth.signOut();
      return const Success(null);
    } on FirebaseAuthException catch (error) {
      return Failure(AuthException(_mapAuthError(error.code), error));
    } catch (error) {
      return Failure(
        AuthException('Unable to sign out cleanly. Please try again.', error),
      );
    }
  }

  static String mapFirebaseErrorCode(String code) => _mapAuthError(code);

  static String _mapAuthError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
        return 'No account found with that email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
        return 'Invalid email or password. Please check and try again.';
      case 'email-already-in-use':
        return 'An account already exists for that email address.';
      case 'weak-password':
        return 'Please choose a stronger password (at least 8 characters with a number).';
      case 'network-request-failed':
        return 'No internet connection. Please check your network and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }
}
