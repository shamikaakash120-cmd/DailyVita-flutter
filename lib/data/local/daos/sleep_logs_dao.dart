import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'sleep_logs_dao.g.dart';

/// Data Access Object for sleep duration logs.
@DriftAccessor(tables: [SleepLogs])
class SleepLogsDao extends DatabaseAccessor<AppDatabase>
    with _$SleepLogsDaoMixin {
  SleepLogsDao(super.db);

  Stream<List<SleepLog>> watchSleepLogs(String userId) {
    return (select(sleepLogs)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Stream<List<SleepLog>> watchSleepLogsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(sleepLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.loggedAt.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Future<void> insertSleepLog(SleepLogsCompanion entry) {
    return into(sleepLogs).insert(entry);
  }

  Future<void> updateSleepLog(SleepLogsCompanion entry) {
    return into(sleepLogs).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteSleepLog(String id, {DateTime? deletedAt}) {
    return (update(sleepLogs)..where((t) => t.id.equals(id))).write(
      SleepLogsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<SleepLog>> getPendingSync(String userId) {
    return (select(sleepLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<List<SleepLog>> getUnsynced(String userId) {
    return (select(sleepLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<SleepLog?> getById(String id) {
    return (select(sleepLogs)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(sleepLogs)..where((t) => t.id.equals(id))).write(
      const SleepLogsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(sleepLogs)..where((t) => t.id.equals(id))).write(
      const SleepLogsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
