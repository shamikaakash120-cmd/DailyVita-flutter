import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'set_logs_dao.g.dart';

/// Data Access Object for individual completed sets logged during workout sessions.
@DriftAccessor(tables: [SetLogs, WorkoutExercises])
class SetLogsDao extends DatabaseAccessor<AppDatabase> with _$SetLogsDaoMixin {
  SetLogsDao(super.db);

  Stream<List<SetLog>> watchForUser(String userId) {
    return (select(setLogs)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm.desc(t.completedAt),
            (t) => OrderingTerm.asc(t.setIndex),
          ]))
        .watch();
  }

  Stream<List<SetLog>> watchForWorkout(String userId, String workoutId) {
    return (select(setLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.workoutId.equals(workoutId) &
                t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.setIndex)]))
        .watch();
  }

  /// Returns all active set logs joined with their exercise name for [userId].
  Future<List<({SetLog log, String exerciseName})>> getAllWithExerciseName(
    String userId,
  ) async {
    final query = select(setLogs).join([
      innerJoin(
        workoutExercises,
        workoutExercises.id.equalsExp(setLogs.exerciseId),
      ),
    ])
      ..where(
        setLogs.userId.equals(userId) &
            setLogs.isDeleted.equals(false) &
            workoutExercises.isDeleted.equals(false),
      )
      ..orderBy([
        OrderingTerm.desc(setLogs.completedAt),
        OrderingTerm.asc(setLogs.setIndex),
      ]);

    final rows = await query.get();
    return rows
        .map(
          (row) => (
            log: row.readTable(setLogs),
            exerciseName: row.readTable(workoutExercises).name,
          ),
        )
        .toList(growable: false);
  }

  Future<void> upsertSetLog(SetLogsCompanion entry) {
    return into(setLogs).insertOnConflictUpdate(entry);
  }

  Future<List<SetLog>> getUnsynced(String userId) {
    return (select(setLogs)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                (t.syncStatus.equalsValue(SyncStatus.pending) |
                    t.syncStatus.equalsValue(SyncStatus.failed)),
          ))
        .get();
  }

  Future<SetLog?> getById(String id) {
    return (select(setLogs)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(setLogs)..where((t) => t.id.equals(id))).write(
      const SetLogsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(setLogs)..where((t) => t.id.equals(id))).write(
      const SetLogsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }
}
