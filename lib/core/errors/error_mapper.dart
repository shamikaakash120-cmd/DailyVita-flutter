import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';
import 'error_messages.dart';

/// Maps raw platform, Firebase, network, timeout, and Drift/SQLite exceptions
/// into a consistent [AppFailure] with a user-friendly message.
class ErrorMapper {
  const ErrorMapper._();

  static AppFailure map(Object error, [StackTrace? stackTrace]) {
    if (error is AppFailure) return error;

    if (error is TimeoutException) {
      return TimeoutFailure(
        ErrorMessages.timeout,
        error,
        'TimeoutException: ${error.message ?? 'exceeded limit'}',
      );
    }

    if (error is SocketException) {
      return NetworkFailure(
        ErrorMessages.noInternetOfflineSave,
        error,
        'SocketException',
      );
    }

    if (error is FormatException) {
      return ValidationFailure(
        ErrorMessages.validationFailed,
        error,
        'FormatException: ${error.message}',
      );
    }

    if (error is FirebaseAuthException) {
      return _mapFirebaseAuth(error);
    }

    if (error is FirebaseException) {
      return _mapFirebaseException(error);
    }

    if (error is DriftWrappedException ||
        error is InvalidDataException ||
        error.runtimeType.toString().contains('Sqlite') ||
        error.runtimeType.toString().contains('Drift')) {
      return StorageFailure(
        ErrorMessages.storageError,
        error,
        error.runtimeType.toString(),
      );
    }

    return UnknownFailure(
      ErrorMessages.genericError,
      error,
      error.runtimeType.toString(),
    );
  }

  static AppFailure _mapFirebaseAuth(FirebaseAuthException error) {
    final detail = 'FirebaseAuthException(${error.code})';
    return switch (error.code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        AuthFailure(ErrorMessages.wrongCredentials, error, detail, false),
      'invalid-email' =>
        AuthFailure(ErrorMessages.invalidEmail, error, detail, false),
      'email-already-in-use' =>
        AuthFailure(ErrorMessages.emailInUse, error, detail, false),
      'weak-password' =>
        AuthFailure(ErrorMessages.weakPassword, error, detail, false),
      'user-disabled' =>
        AuthFailure(ErrorMessages.userDisabled, error, detail, false),
      'too-many-requests' =>
        AuthFailure(ErrorMessages.rateLimited, error, detail, false),
      'user-token-expired' ||
      'requires-recent-login' =>
        AuthFailure(ErrorMessages.sessionExpired, error, detail, false),
      'network-request-failed' =>
        NetworkFailure(ErrorMessages.offlineActionRequired, error, detail, true),
      _ => AuthFailure(ErrorMessages.authGeneric, error, detail, false),
    };
  }

  static AppFailure _mapFirebaseException(FirebaseException error) {
    final detail = 'FirebaseException(${error.plugin}/${error.code})';
    return switch (error.code) {
      'permission-denied' =>
        PermissionFailure(ErrorMessages.permissionDenied, error, detail, false),
      'unauthenticated' =>
        AuthFailure(ErrorMessages.sessionExpired, error, detail, false),
      'unavailable' =>
        NetworkFailure(ErrorMessages.noInternetOfflineSave, error, detail, true),
      'deadline-exceeded' =>
        TimeoutFailure(ErrorMessages.timeout, error, detail, true),
      'not-found' =>
        NotFoundFailure(ErrorMessages.notFound, error, detail, false),
      'already-exists' ||
      'aborted' =>
        ConflictFailure(ErrorMessages.conflict, error, detail, true),
      'resource-exhausted' =>
        SyncFailure(ErrorMessages.rateLimited, error, detail, false),
      'invalid-argument' ||
      'failed-precondition' =>
        ValidationFailure(ErrorMessages.validationFailed, error, detail, false),
      _ => SyncFailure(ErrorMessages.syncPaused, error, detail, true),
    };
  }
}
