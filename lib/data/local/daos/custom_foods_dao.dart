import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'custom_foods_dao.g.dart';

/// Data Access Object for user-defined custom foods & favorites.
@DriftAccessor(tables: [CustomFoods])
class CustomFoodsDao extends DatabaseAccessor<AppDatabase>
    with _$CustomFoodsDaoMixin {
  CustomFoodsDao(super.db);

  Stream<List<CustomFood>> watchActiveCustomFoods(String userId) {
    return (select(customFoods)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm.desc(t.isFavorite),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .watch();
  }

  Future<List<CustomFood>> getActiveCustomFoods(String userId) {
    return (select(customFoods)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm.desc(t.isFavorite),
            (t) => OrderingTerm.asc(t.name),
          ]))
        .get();
  }

  Future<CustomFood?> getById(String id) {
    return (select(customFoods)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> insertCustomFood(CustomFoodsCompanion entry) {
    return into(customFoods).insert(entry);
  }

  Future<void> updateCustomFood(CustomFoodsCompanion entry) {
    return into(customFoods).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteCustomFood(String id, {DateTime? deletedAt}) {
    return (update(customFoods)..where((t) => t.id.equals(id))).write(
      CustomFoodsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<void> restoreCustomFood(String id, {DateTime? restoredAt}) {
    return (update(customFoods)..where((t) => t.id.equals(id))).write(
      CustomFoodsCompanion(
        isDeleted: const Value(false),
        updatedAt: Value(restoredAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<CustomFood>> getPendingSync(String userId) {
    return (select(customFoods)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equals(SyncStatus.pending.name) |
                    t.syncStatus.equals(SyncStatus.failed.name)),
          ))
        .get();
  }

  Future<void> markSynced(String id) {
    return (update(customFoods)..where((t) => t.id.equals(id))).write(
      const CustomFoodsCompanion(
        syncStatus: Value(SyncStatus.synced),
      ),
    );
  }

  Future<void> markFailed(String id) {
    return (update(customFoods)..where((t) => t.id.equals(id))).write(
      const CustomFoodsCompanion(
        syncStatus: Value(SyncStatus.failed),
      ),
    );
  }

  Future<void> upsertFromRemote(CustomFoodsCompanion entry) {
    return into(customFoods).insertOnConflictUpdate(entry);
  }
}
