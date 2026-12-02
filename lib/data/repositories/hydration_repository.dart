import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/water_logs_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for daily hydration logs.
class HydrationRepository {
  HydrationRepository(
    this._waterLogsDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final WaterLogsDao _waterLogsDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<WaterLog>> watchWaterLogs(String userId) {
    return _waterLogsDao.watchWaterLogs(userId);
  }

  Stream<List<WaterLog>> watchWaterLogsForDay(String userId, DateTime day) {
    return _waterLogsDao.watchWaterLogsInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<Result<String>> logWater({
    required String userId,
    required int glasses,
    required DateTime loggedAt,
  }) {
    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _waterLogsDao.insertWaterLog(
          WaterLogsCompanion.insert(
            id: id,
            userId: userId,
            glasses: glasses,
            loggedAt: loggedAt,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save water intake locally.',
    );
  }

  Future<Result<void>> updateWaterLog({
    required WaterLog existing,
    required int glasses,
    required DateTime loggedAt,
  }) {
    return guardLocalWrite(
      write: () => _waterLogsDao.updateWaterLog(
        WaterLogsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          glasses: Value(glasses),
          loggedAt: Value(loggedAt),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update water intake locally.',
    );
  }

  Future<Result<void>> deleteWaterLog(String logId) {
    return guardLocalWrite(
      write: () => _waterLogsDao.softDeleteWaterLog(logId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete water log locally.',
    );
  }

  Future<Result<void>> restoreWaterLog(String logId) {
    return guardLocalWrite(
      write: () => _waterLogsDao.restoreWaterLog(logId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore water log locally.',
    );
  }

  /// Removes one glass from the most recent water log for [day] without ever
  /// allowing a negative glass count.
  Future<Result<String?>> removeLatestGlassForDay(
    String userId,
    DateTime day,
  ) async {
    final logs = await watchWaterLogsForDay(userId, day).first;
    final positiveLogs = logs.where((l) => l.glasses > 0).toList();
    if (positiveLogs.isEmpty) {
      return const Success(null);
    }

    final latest = positiveLogs.first;
    if (latest.glasses > 1) {
      final res = await updateWaterLog(
        existing: latest,
        glasses: latest.glasses - 1,
        loggedAt: latest.loggedAt,
      );
      return res.when(
        success: (_) => Success(latest.id),
        failure: (err) => Failure(err),
      );
    }

    final res = await deleteWaterLog(latest.id);
    return res.when(
      success: (_) => Success(latest.id),
      failure: (err) => Failure(err),
    );
  }
}
