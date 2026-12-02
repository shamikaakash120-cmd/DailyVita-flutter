import 'dart:async';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';

/// Shared helper for offline-first repository writes:
/// commits locally first, triggers non-blocking background sync on success,
/// and maps unexpected storage errors into a friendly [Failure].
Future<Result<T>> guardLocalWrite<T>({
  required Future<T> Function() write,
  Future<void> Function()? onSyncTrigger,
  String errorMessage = 'Could not save your changes locally. Please try again.',
}) async {
  try {
    final result = await write();
    if (onSyncTrigger != null) {
      unawaited(onSyncTrigger());
    }
    return Success(result);
  } on AppException catch (error) {
    return Failure(error);
  } catch (error) {
    return Failure(StorageException(errorMessage, error));
  }
}
