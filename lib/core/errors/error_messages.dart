/// Centralized user-facing error messages for consistent, friendly copy.
abstract final class ErrorMessages {
  static const String noInternetOfflineSave =
      'No internet connection. Your changes are saved and will sync later.';
  static const String offlineActionRequired =
      'You are offline. Please connect to the internet and try again.';
  static const String timeout =
      'The request timed out. Please check your connection and try again.';
  static const String sessionExpired =
      'Your session has expired. Please log in again.';
  static const String permissionDenied =
      'You do not have permission to perform this action.';
  static const String notFound =
      'We could not find what you were looking for.';
  static const String conflict =
      'This item was updated elsewhere. Please refresh and try again.';
  static const String rateLimited =
      'Too many attempts. Please wait a moment before trying again.';
  static const String storageError =
      'Could not save your changes locally. Please try again.';
  static const String syncPaused =
      'Sync paused. We will retry when you are back online.';
  static const String validationFailed =
      'Please check the highlighted fields and try again.';
  static const String genericError =
      'Something went wrong. Please try again.';

  // Auth-specific friendly messages
  static const String invalidEmail = 'Enter a valid email address.';
  static const String wrongCredentials = 'Incorrect email or password.';
  static const String emailInUse =
      'An account with this email already exists.';
  static const String weakPassword =
      'Choose a stronger password (at least 6 characters).';
  static const String userDisabled =
      'This account has been disabled. Contact support for help.';
  static const String authGeneric =
      'Unable to complete sign-in right now. Please try again.';
}
