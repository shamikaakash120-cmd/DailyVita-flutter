import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'meals_dao.g.dart';

/// Data Access Object for local meal logs and day-range nutrition queries.
@DriftAccessor(tables: [Meals])
class MealsDao extends DatabaseAccessor<AppDatabase> with _$MealsDaoMixin {
  MealsDao(super.db);

  Stream<List<Meal>> watchActiveMeals(String userId) {
    return (select(meals)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Stream<List<Meal>> watchMealsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(meals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.loggedAt.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)]))
        .watch();
  }

  Future<void> insertMeal(MealsCompanion entry) {
    return into(meals).insert(entry);
  }

  Future<void> updateMeal(MealsCompanion entry) {
    return into(meals).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteMeal(String id, {DateTime? deletedAt}) {
    return (update(meals)..where((t) => t.id.equals(id))).write(
      MealsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<void> restoreMeal(String id, {DateTime? restoredAt}) {
    return (update(meals)..where((t) => t.id.equals(id))).write(
      MealsCompanion(
        isDeleted: const Value(false),
        updatedAt: Value(restoredAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<Meal>> getPendingSync(String userId) {
    return (select(meals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<List<Meal>> getUnsynced(String userId) {
    return (select(meals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<Meal?> getById(String id) {
    return (select(meals)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(meals)..where((t) => t.id.equals(id))).write(
      const MealsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(meals)..where((t) => t.id.equals(id))).write(
      const MealsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
