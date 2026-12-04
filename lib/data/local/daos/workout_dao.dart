import 'package:drift/drift.dart';

import '../../../domain/entities/sync_metadata.dart';
import '../app_database.dart';
import '../tables.dart';

part 'workout_dao.g.dart';

/// Data Access Object for local workout and exercise queries.
@DriftAccessor(tables: [Workouts, WorkoutExercises])
class WorkoutDao extends DatabaseAccessor<AppDatabase> with _$WorkoutDaoMixin {
  WorkoutDao(super.db);

  Stream<List<Workout>> watchActiveWorkouts(String userId) {
    return (select(workouts)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.isRoutine.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.performedAt)]))
        .watch();
  }

  Stream<List<Workout>> watchRoutines(String userId) {
    return (select(workouts)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.isRoutine.equals(true),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  /// Streams workouts filtered by optional [query] (case-insensitive substring
  /// match on workout `name` or any active exercise `name`) and optional [type].
  Stream<List<Workout>> watchFilteredWorkouts(
    String userId, {
    String? query,
    WorkoutType? type,
  }) {
    final trimmed = query?.trim();
    return (select(workouts)
          ..where((t) {
            Expression<bool> predicate =
                t.userId.equals(userId) &
                t.isDeleted.equals(false) &
                t.isRoutine.equals(false);
            if (trimmed != null && trimmed.isNotEmpty) {
              final pattern = '%${trimmed.toLowerCase()}%';
              final exerciseMatch = existsQuery(
                select(workoutExercises)..where(
                  (e) =>
                      e.workoutId.equalsExp(t.id) &
                      e.isDeleted.equals(false) &
                      e.name.lower().like(pattern),
                ),
              );
              predicate =
                  predicate & (t.name.lower().like(pattern) | exerciseMatch);
            }
            if (type != null) {
              predicate = predicate & t.type.equalsValue(type);
            }
            return predicate;
          })
          ..orderBy([(t) => OrderingTerm.desc(t.performedAt)]))
        .watch();
  }

  Future<void> insertWorkout(WorkoutsCompanion entry) {
    return into(workouts).insert(entry);
  }

  Future<void> updateWorkout(WorkoutsCompanion entry) {
    return into(workouts).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteWorkout(String id, {DateTime? deletedAt}) {
    return (update(workouts)..where((t) => t.id.equals(id))).write(
      WorkoutsCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<void> restoreWorkout(String id, {DateTime? restoredAt}) {
    return (update(workouts)..where((t) => t.id.equals(id))).write(
      WorkoutsCompanion(
        isDeleted: const Value(false),
        updatedAt: Value(restoredAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  /// Atomically saves a workout together with its exercises and soft-deletes
  /// any removed exercises inside a single SQLite transaction.
  Future<void> saveWorkoutWithExercises({
    required WorkoutsCompanion workout,
    required List<WorkoutExercisesCompanion> exercisesToUpsert,
    required List<String> exerciseIdsToDelete,
    required DateTime timestamp,
  }) {
    return transaction(() async {
      await into(workouts).insertOnConflictUpdate(workout);
      for (final exercise in exercisesToUpsert) {
        await into(workoutExercises).insertOnConflictUpdate(exercise);
      }
      for (final id in exerciseIdsToDelete) {
        await (update(workoutExercises)..where((t) => t.id.equals(id))).write(
          WorkoutExercisesCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(timestamp),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
      }
    });
  }

  Future<List<Workout>> getPendingSync(String userId) {
    return (select(workouts)..where(
          (t) =>
              t.userId.equals(userId) &
              t.syncStatus.equalsValue(SyncStatus.pending),
        ))
        .get();
  }

  Future<List<Workout>> getUnsynced(String userId) {
    return (select(workouts)..where(
          (t) =>
              t.userId.equals(userId) &
              (t.syncStatus.equalsValue(SyncStatus.pending) |
                  t.syncStatus.equalsValue(SyncStatus.failed)),
        ))
        .get();
  }

  Future<Workout?> getById(String id) {
    return (select(workouts)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markSynced(String id) {
    return (update(workouts)..where((t) => t.id.equals(id))).write(
      const WorkoutsCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markFailed(String id) {
    return (update(workouts)..where((t) => t.id.equals(id))).write(
      const WorkoutsCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }

  // --- Workout Exercises ---

  Stream<List<WorkoutExercise>> watchExercisesForUser(String userId) {
    return (select(workoutExercises)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  Stream<List<WorkoutExercise>> watchExercisesForWorkout(
    String userId,
    String workoutId,
  ) {
    return (select(workoutExercises)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.workoutId.equals(workoutId) &
                t.isDeleted.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  Future<void> insertExercise(WorkoutExercisesCompanion entry) {
    return into(workoutExercises).insert(entry);
  }

  Future<void> updateExercise(WorkoutExercisesCompanion entry) {
    return into(workoutExercises).insertOnConflictUpdate(entry);
  }

  Future<void> softDeleteExercise(String id, {DateTime? deletedAt}) {
    return (update(workoutExercises)..where((t) => t.id.equals(id))).write(
      WorkoutExercisesCompanion(
        isDeleted: const Value(true),
        updatedAt: Value(deletedAt ?? DateTime.now()),
        syncStatus: const Value(SyncStatus.pending),
      ),
    );
  }

  Future<List<WorkoutExercise>> getPendingExercises(String userId) {
    return (select(workoutExercises)..where(
          (t) =>
              t.userId.equals(userId) &
              t.syncStatus.equalsValue(SyncStatus.pending),
        ))
        .get();
  }

  Future<List<WorkoutExercise>> getUnsyncedExercises(String userId) {
    return (select(workoutExercises)..where(
          (t) =>
              t.userId.equals(userId) &
              (t.syncStatus.equalsValue(SyncStatus.pending) |
                  t.syncStatus.equalsValue(SyncStatus.failed)),
        ))
        .get();
  }

  Future<WorkoutExercise?> getExerciseById(String id) {
    return (select(
      workoutExercises,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markExerciseSynced(String id) {
    return (update(workoutExercises)..where((t) => t.id.equals(id))).write(
      const WorkoutExercisesCompanion(syncStatus: Value(SyncStatus.synced)),
    );
  }

  Future<void> markExerciseFailed(String id) {
    return (update(workoutExercises)..where((t) => t.id.equals(id))).write(
      const WorkoutExercisesCompanion(syncStatus: Value(SyncStatus.failed)),
    );
  }

  /// Atomically updates the workout's `performedAt` and `durationMin` and
  /// inserts all completed [setLogEntries] in a single SQLite transaction.
  Future<void> saveWorkoutSession({
    required WorkoutsCompanion workoutUpdate,
    required List<SetLogsCompanion> setLogEntries,
  }) {
    return transaction(() async {
      await into(workouts).insertOnConflictUpdate(workoutUpdate);
      for (final entry in setLogEntries) {
        await into(attachedDatabase.setLogs).insertOnConflictUpdate(entry);
      }
    });
  }
}
