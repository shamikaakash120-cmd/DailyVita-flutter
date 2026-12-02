import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/workout_dao.dart';
import '../local/tables.dart';
import 'repository_helpers.dart';

/// Offline-first repository for workouts and exercises.
class WorkoutRepository {
  WorkoutRepository(
    this._workoutDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final WorkoutDao _workoutDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<Workout>> watchWorkouts(
    String userId, {
    String? query,
    WorkoutType? type,
  }) {
    if ((query == null || query.trim().isEmpty) && type == null) {
      return _workoutDao.watchActiveWorkouts(userId);
    }
    return _workoutDao.watchFilteredWorkouts(
      userId,
      query: query,
      type: type,
    );
  }

  Stream<List<WorkoutExercise>> watchExercises(
    String userId,
    String workoutId,
  ) {
    return _workoutDao.watchExercisesForWorkout(userId, workoutId);
  }

  Future<Result<String>> addWorkout({
    required String userId,
    required String name,
    required WorkoutType type,
    required int durationMin,
    required DateTime performedAt,
    String? notes,
  }) {
    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _workoutDao.insertWorkout(
          WorkoutsCompanion.insert(
            id: id,
            userId: userId,
            name: name.trim(),
            type: type,
            durationMin: durationMin,
            notes: Value(notes?.trim()),
            performedAt: performedAt,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save workout locally.',
    );
  }

  Future<Result<void>> updateWorkout({
    required Workout existing,
    required String name,
    required WorkoutType type,
    required int durationMin,
    required DateTime performedAt,
    String? notes,
  }) {
    return guardLocalWrite(
      write: () => _workoutDao.updateWorkout(
        WorkoutsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          name: Value(name.trim()),
          type: Value(type),
          durationMin: Value(durationMin),
          notes: Value(notes?.trim()),
          performedAt: Value(performedAt),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update workout locally.',
    );
  }

  Future<Result<void>> deleteWorkout(String workoutId) {
    return guardLocalWrite(
      write: () => _workoutDao.softDeleteWorkout(workoutId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete workout locally.',
    );
  }

  Future<Result<String>> addExercise({
    required String userId,
    required String workoutId,
    required String name,
    required int sets,
    required int reps,
    double weightKg = 0.0,
    int orderIndex = 0,
  }) {
    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _workoutDao.insertExercise(
          WorkoutExercisesCompanion.insert(
            id: id,
            userId: userId,
            workoutId: workoutId,
            name: name.trim(),
            sets: sets,
            reps: reps,
            weightKg: Value(weightKg),
            orderIndex: Value(orderIndex),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save exercise locally.',
    );
  }

  Future<Result<void>> updateExercise({
    required WorkoutExercise existing,
    required String name,
    required int sets,
    required int reps,
    required double weightKg,
    required int orderIndex,
  }) {
    return guardLocalWrite(
      write: () => _workoutDao.updateExercise(
        WorkoutExercisesCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          workoutId: Value(existing.workoutId),
          name: Value(name.trim()),
          sets: Value(sets),
          reps: Value(reps),
          weightKg: Value(weightKg),
          orderIndex: Value(orderIndex),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update exercise locally.',
    );
  }

  Future<Result<void>> deleteExercise(String exerciseId) {
    return guardLocalWrite(
      write: () => _workoutDao.softDeleteExercise(exerciseId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete exercise locally.',
    );
  }
}
