import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/sleep_logs_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for sleep duration logs.
class SleepRepository {
  SleepRepository(
    this._sleepLogsDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final SleepLogsDao _sleepLogsDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<SleepLog>> watchSleepLogs(String userId) {
    return _sleepLogsDao.watchSleepLogs(userId);
  }

  Stream<List<SleepLog>> watchSleepLogsForDay(String userId, DateTime day) {
    return _sleepLogsDao.watchSleepLogsInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<Result<String>> logSleep({
    required String userId,
    required double hours,
    required DateTime loggedAt,
  }) {
    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _sleepLogsDao.insertSleepLog(
          SleepLogsCompanion.insert(
            id: id,
            userId: userId,
            hours: hours,
            loggedAt: loggedAt,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save sleep log locally.',
    );
  }

  Future<Result<void>> updateSleepLog({
    required SleepLog existing,
    required double hours,
    required DateTime loggedAt,
  }) {
    return guardLocalWrite(
      write: () => _sleepLogsDao.updateSleepLog(
        SleepLogsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          hours: Value(hours),
          loggedAt: Value(loggedAt),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update sleep log locally.',
    );
  }

  Future<Result<void>> deleteSleepLog(String logId) {
    return guardLocalWrite(
      write: () => _sleepLogsDao.softDeleteSleepLog(logId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete sleep log locally.',
    );
  }

  /// Enforces one sleep entry per calendar day by updating any existing log
  /// for [date] or inserting a new one if none exists.
  Future<Result<String>> saveSleepForDay({
    required String userId,
    required double hours,
    required DateTime date,
  }) async {
    final existingList = await watchSleepLogsForDay(userId, date).first;
    if (existingList.isNotEmpty) {
      final existing = existingList.first;
      final res = await updateSleepLog(
        existing: existing,
        hours: hours,
        loggedAt: existing.loggedAt,
      );
      return res.when(
        success: (_) => Success(existing.id),
        failure: (err) => Failure(err),
      );
    }

    return logSleep(
      userId: userId,
      hours: hours,
      loggedAt: date,
    );
  }
}
