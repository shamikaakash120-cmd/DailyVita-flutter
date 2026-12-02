import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'water_logs_dao.g.dart';

/// Data Access Object for daily hydration logs.
@DriftAccessor(tables: [WaterLogs])
class WaterLogsDao extends DatabaseAccessor<AppDatabase>
    with _$WaterLogsDaoMixin {
  WaterLogsDao(super.db);

  Stream<List<WaterLog>> watchWaterLogs(String userId) {
    return (select(waterLogs)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Stream<List<WaterLog>> watchWaterLogsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(waterLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.loggedAt.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Future<void> insertWaterLog(WaterLogsCompanion entry) {
    return into(waterLogs).insert(entry);
  }

  Future<void> updateWaterLog(WaterLogsCompanion entry) {
    return into(waterLogs).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteWaterLog(String id, {DateTime? deletedAt}) {
    return (update(waterLogs)..where((t) => t.id.equals(id))).write(
      WaterLogsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<void> restoreWaterLog(String id, {DateTime? restoredAt}) {
    return (update(waterLogs)..where((t) => t.id.equals(id))).write(
      WaterLogsCompanion(
        isDeleted: const Value(false),
        updatedAt: Value(restoredAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<WaterLog>> getPendingSync(String userId) {
    return (select(waterLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<List<WaterLog>> getUnsynced(String userId) {
    return (select(waterLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<WaterLog?> getById(String id) {
    return (select(waterLogs)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(waterLogs)..where((t) => t.id.equals(id))).write(
      const WaterLogsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(waterLogs)..where((t) => t.id.equals(id))).write(
      const WaterLogsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
