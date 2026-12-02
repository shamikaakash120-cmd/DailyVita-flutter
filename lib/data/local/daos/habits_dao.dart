import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'habits_dao.g.dart';

/// Data Access Object for daily habit completions.
@DriftAccessor(tables: [HabitCompletions])
class HabitsDao extends DatabaseAccessor<AppDatabase> with _$HabitsDaoMixin {
  HabitsDao(super.db);

  Stream<List<HabitCompletion>> watchHabitCompletions(String userId) {
    return (select(habitCompletions)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  Stream<List<HabitCompletion>> watchHabitCompletionsInRange(
    String userId,
    DateTime start,
    DateTime end,
  ) {
    return (select(habitCompletions)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.date.isBetweenValues(start, end),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  Future<void> insertHabitCompletion(HabitCompletionsCompanion entry) {
    return into(habitCompletions).insert(entry);
  }

  Future<void> updateHabitCompletion(HabitCompletionsCompanion entry) {
    return into(habitCompletions).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteHabitCompletion(String id, {DateTime? deletedAt}) {
    return (update(habitCompletions)..where((t) => t.id.equals(id))).write(
      HabitCompletionsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<HabitCompletion>> getPendingSync(String userId) {
    return (select(habitCompletions)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.syncStatus.equalsValue(SyncStatus.pending),
          ))
        .get();
  }

  Future<List<HabitCompletion>> getUnsynced(String userId) {
    return (select(habitCompletions)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<HabitCompletion?> getById(String id) {
    return (select(habitCompletions)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(habitCompletions)..where((t) => t.id.equals(id))).write(
      const HabitCompletionsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(habitCompletions)..where((t) => t.id.equals(id))).write(
      const HabitCompletionsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
