/// Base exception types for predictable, user-friendly error handling.
sealed class AppException implements Exception {
  const AppException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class NetworkException extends AppException {
  const NetworkException([
    super.message = 'Unable to connect. Your changes are saved locally.',
    super.cause,
  ]);
}

class AuthException extends AppException {
  const AuthException(super.message, [super.cause]);
}

class StorageException extends AppException {
  const StorageException([
    super.message = 'Could not read or write local health data.',
    super.cause,
  ]);
}

class SyncException extends AppException {
  const SyncException([
    super.message = 'Sync paused. We will retry when you are back online.',
    super.cause,
  ]);
}

class ValidationException extends AppException {
  const ValidationException(super.message, [super.cause]);
}
