import 'dart:async';

import '../../core/errors/app_exception.dart';
import '../../core/errors/error_mapper.dart';
import '../../core/errors/result.dart';
import '../../core/utils/app_logger.dart';

/// Shared helper for offline-first repository writes:
/// commits locally first, triggers non-blocking background sync on success,
/// and maps unexpected storage errors into a friendly [AppFailure].
Future<Result<T>> guardLocalWrite<T>({
  required Future<T> Function() write,
  Future<void> Function()? onSyncTrigger,
  String? errorMessage,
}) async {
  try {
    final result = await write();
    if (onSyncTrigger != null) {
      unawaited(onSyncTrigger());
    }
    return Success(result);
  } on AppException catch (error) {
    AppLogger.instance.warning('Repository', error.message, error);
    return Failure(error);
  } catch (error, stack) {
    final mapped = ErrorMapper.map(error, stack);
    AppLogger.instance.error(
      'Repository',
      errorMessage ?? mapped.message,
      error,
      stack,
    );
    if (errorMessage != null && mapped is UnknownFailure) {
      return Failure(StorageFailure(errorMessage, error, mapped.technicalDetail));
    }
    return Failure(mapped);
  }
}
