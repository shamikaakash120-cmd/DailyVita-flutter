import 'error_messages.dart';

/// Base failure type for predictable, user-friendly error handling across all layers.
sealed class AppException implements Exception {
  const AppException(
    this.message, [
    this.cause,
    this.technicalDetail,
    this.retryable = true,
  ]);

  final String message;
  final Object? cause;
  final String? technicalDetail;
  final bool retryable;

  @override
  String toString() => message;
}

typedef AppFailure = AppException;

class NetworkFailure extends AppException {
  const NetworkFailure([
    super.message = ErrorMessages.noInternetOfflineSave,
    super.cause,
    super.technicalDetail,
    super.retryable = true,
  ]);
}

class AuthFailure extends AppException {
  const AuthFailure(
    super.message, [
    super.cause,
    super.technicalDetail,
    super.retryable = false,
  ]);
}

class PermissionFailure extends AppException {
  const PermissionFailure([
    super.message = ErrorMessages.permissionDenied,
    super.cause,
    super.technicalDetail,
    super.retryable = false,
  ]);
}

class NotFoundFailure extends AppException {
  const NotFoundFailure([
    super.message = ErrorMessages.notFound,
    super.cause,
    super.technicalDetail,
    super.retryable = false,
  ]);
}

class ValidationFailure extends AppException {
  const ValidationFailure(
    super.message, [
    super.cause,
    super.technicalDetail,
    super.retryable = false,
  ]);
}

class ConflictFailure extends AppException {
  const ConflictFailure([
    super.message = ErrorMessages.conflict,
    super.cause,
    super.technicalDetail,
    super.retryable = true,
  ]);
}

class TimeoutFailure extends AppException {
  const TimeoutFailure([
    super.message = ErrorMessages.timeout,
    super.cause,
    super.technicalDetail,
    super.retryable = true,
  ]);
}

class StorageFailure extends AppException {
  const StorageFailure([
    super.message = ErrorMessages.storageError,
    super.cause,
    super.technicalDetail,
    super.retryable = true,
  ]);
}

class SyncFailure extends AppException {
  const SyncFailure([
    super.message = ErrorMessages.syncPaused,
    super.cause,
    super.technicalDetail,
    super.retryable = true,
  ]);
}

class UnknownFailure extends AppException {
  const UnknownFailure([
    super.message = ErrorMessages.genericError,
    super.cause,
    super.technicalDetail,
    super.retryable = true,
  ]);
}

// Backwards-compatible aliases for existing callers.
typedef NetworkException = NetworkFailure;
typedef AuthException = AuthFailure;
typedef StorageException = StorageFailure;
typedef SyncException = SyncFailure;
typedef ValidationException = ValidationFailure;
