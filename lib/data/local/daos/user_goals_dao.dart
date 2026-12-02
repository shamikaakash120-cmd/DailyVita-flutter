import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'user_goals_dao.g.dart';

/// Data Access Object for per-user daily health targets.
@DriftAccessor(tables: [UserGoals])
class UserGoalsDao extends DatabaseAccessor<AppDatabase>
    with _$UserGoalsDaoMixin {
  UserGoalsDao(super.db);

  Stream<UserGoal?> watchUserGoal(String userId) {
    return (select(userGoals)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
          ..limit(1))
        .watchSingleOrNull();
  }

  Future<void> insertUserGoal(UserGoalsCompanion entry) {
    return into(userGoals).insert(entry);
  }

  Future<void> updateUserGoal(UserGoalsCompanion entry) {
    return into(userGoals).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteUserGoal(String id, {DateTime? deletedAt}) {
    return (update(userGoals)..where((t) => t.id.equals(id))).write(
      UserGoalsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<UserGoal>> getPendingSync(String userId) {
    return (select(userGoals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<List<UserGoal>> getUnsynced(String userId) {
    return (select(userGoals)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<UserGoal?> getById(String id) {
    return (select(userGoals)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(userGoals)..where((t) => t.id.equals(id))).write(
      const UserGoalsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(userGoals)..where((t) => t.id.equals(id))).write(
      const UserGoalsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
