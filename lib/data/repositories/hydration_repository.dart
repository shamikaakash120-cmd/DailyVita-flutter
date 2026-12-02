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
}
