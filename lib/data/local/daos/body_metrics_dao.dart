import 'package:drift/drift.dart';

import '../../../core/utils/date_utils.dart';
import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'body_metrics_dao.g.dart';

/// Data Access Object for daily body weight measurements (one entry per day).
@DriftAccessor(tables: [BodyMetrics])
class BodyMetricsDao extends DatabaseAccessor<AppDatabase>
    with _$BodyMetricsDaoMixin {
  BodyMetricsDao(super.db);

  Stream<List<BodyMetric>> watchAll(String userId) {
    return (select(bodyMetrics)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.loggedAt)]))
        .watch();
  }

  Stream<BodyMetric?> watchLatest(String userId) {
    return (select(bodyMetrics)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  Stream<List<BodyMetric>> watchInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(bodyMetrics)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.loggedAt.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.loggedAt)]))
        .watch();
  }

  Future<BodyMetric?> getForDay(String userId, DateTime day) {
    final start = AppDateUtils.startOfDay(day);
    final end = AppDateUtils.endOfDay(day);
    return (select(bodyMetrics)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.loggedAt.isBiggerOrEqualValue(start) &
                t.loggedAt.isSmallerThanValue(end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsertBodyMetric(BodyMetricsCompanion entry) {
    return into(bodyMetrics).insertOnConflictUpdate(entry);
  }

  Future<void> softDelete(String id, {DateTime? deletedAt}) {
    return (update(bodyMetrics)..where((t) => t.id.equals(id))).write(
      BodyMetricsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<BodyMetric>> getPendingSync(String userId) {
    return (select(bodyMetrics)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<List<BodyMetric>> getUnsynced(String userId) {
    return (select(bodyMetrics)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<BodyMetric?> getById(String id) {
    return (select(bodyMetrics)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(bodyMetrics)..where((t) => t.id.equals(id))).write(
      const BodyMetricsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(bodyMetrics)..where((t) => t.id.equals(id))).write(
      const BodyMetricsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
