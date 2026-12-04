import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'planned_meals_dao.g.dart';

/// Data Access Object for local planned meals.
@DriftAccessor(tables: [PlannedMeals])
class PlannedMealsDao extends DatabaseAccessor<AppDatabase>
    with _$PlannedMealsDaoMixin {
  PlannedMealsDao(super.db);

  Stream<List<PlannedMeal>> watchPlannedMealsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(plannedMeals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.plannedDate.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  Future<List<PlannedMeal>> getPlannedMealsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(plannedMeals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.plannedDate.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
  }

  Future<PlannedMeal?> getById(String id) {
    return (select(plannedMeals)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> insertPlannedMeal(PlannedMealsCompanion entry) {
    return into(plannedMeals).insert(entry);
  }

  Future<void> updatePlannedMeal(PlannedMealsCompanion entry) {
    return into(plannedMeals).insertOnConflictUpdate(entry);
  }

  Future<void> softDeletePlannedMeal(String id, {DateTime? deletedAt}) {
    return (update(plannedMeals)..where((t) => t.id.equals(id))).write(
      PlannedMealsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<void> restorePlannedMeal(String id, {DateTime? restoredAt}) {
    return (update(plannedMeals)..where((t) => t.id.equals(id))).write(
      PlannedMealsCompanion(
        isDeleted: const Value(false),
        updatedAt: Value(restoredAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<PlannedMeal>> getPendingSync(String userId) {
    return (select(plannedMeals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equals(SyncStatus.pending.name) |
                    t.syncStatus.equals(SyncStatus.failed.name)),
          ))
        .get();
  }

  Future<void> markSynced(String id) {
    return (update(plannedMeals)..where((t) => t.id.equals(id))).write(
      const PlannedMealsCompanion(
        syncStatus: Value(SyncStatus.synced),
      ),
    );
  }

  Future<void> markFailed(String id) {
    return (update(plannedMeals)..where((t) => t.id.equals(id))).write(
      const PlannedMealsCompanion(
        syncStatus: Value(SyncStatus.failed),
      ),
    );
  }

  Future<void> upsertFromRemote(PlannedMealsCompanion entry) {
    return into(plannedMeals).insertOnConflictUpdate(entry);
  }
}
