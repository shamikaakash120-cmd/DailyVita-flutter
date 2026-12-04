import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'weekly_plan_dao.g.dart';

/// Data Access Object for the user's Monday–Sunday weekly training plan.
@DriftAccessor(tables: [WeeklyPlans])
class WeeklyPlanDao extends DatabaseAccessor<AppDatabase>
    with _$WeeklyPlanDaoMixin {
  WeeklyPlanDao(super.db);

  Stream<List<WeeklyPlan>> watchPlan(String userId) {
    return (select(weeklyPlans)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.dayOfWeek)]))
        .watch();
  }

  Future<WeeklyPlan?> getForDay(String userId, int dayOfWeek) {
    return (select(weeklyPlans)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.dayOfWeek.equals(dayOfWeek) &
                t.isDeleted.equals(false),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> upsertDay(WeeklyPlansCompanion entry) {
    return into(weeklyPlans).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteDay(String userId, int dayOfWeek) {
    return (update(weeklyPlans)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.dayOfWeek.equals(dayOfWeek) &
                t.isDeleted.equals(false),
          ))
        .write(
      WeeklyPlansCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<void> clearRoutineReferences(String userId, String routineId) {
    return (update(weeklyPlans)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.routineId.equals(routineId) &
                t.isDeleted.equals(false),
          ))
        .write(
      WeeklyPlansCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<WeeklyPlan>> getUnsynced(String userId) {
    return (select(weeklyPlans)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<WeeklyPlan?> getById(String id) {
    return (select(weeklyPlans)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(weeklyPlans)..where((t) => t.id.equals(id))).write(
      const WeeklyPlansCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(weeklyPlans)..where((t) => t.id.equals(id))).write(
      const WeeklyPlansCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
