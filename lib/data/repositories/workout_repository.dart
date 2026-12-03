import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/exercise_type.dart';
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

  Stream<List<WorkoutExercise>> watchExercisesForUser(String userId) {
    return _workoutDao.watchExercisesForUser(userId);
  }

  Stream<List<WorkoutExercise>> watchExercises(
    String userId,
    String workoutId,
  ) {
    return _workoutDao.watchExercisesForWorkout(userId, workoutId);
  }

  Future<Workout?> getWorkoutById(String workoutId) {
    return _workoutDao.getById(workoutId);
  }

  Future<List<WorkoutExercise>> getExercisesForWorkout(
    String userId,
    String workoutId,
  ) {
    return _workoutDao.watchExercisesForWorkout(userId, workoutId).first;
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

  Future<Result<void>> restoreWorkout(String workoutId) {
    return guardLocalWrite(
      write: () => _workoutDao.restoreWorkout(workoutId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore workout locally.',
    );
  }

  /// Saves a workout and its exercises atomically in a single Drift transaction.
  Future<Result<String>> saveWorkoutWithExercises({
    required String userId,
    Workout? existingWorkout,
    required String name,
    required WorkoutType type,
    required int durationMin,
    required DateTime performedAt,
    String? notes,
    required List<WorkoutExerciseInput> exercises,
    List<String> removedExerciseIds = const [],
  }) {
    final now = DateTime.now();
    final workoutId = existingWorkout?.id ?? _uuid.v4();
    final trimmedNotes = notes?.trim();

    return guardLocalWrite(
      write: () async {
        final workoutCompanion = WorkoutsCompanion(
          id: Value(workoutId),
          userId: Value(userId),
          name: Value(name.trim()),
          type: Value(type),
          durationMin: Value(durationMin),
          notes: Value(
            trimmedNotes == null || trimmedNotes.isEmpty ? null : trimmedNotes,
          ),
          performedAt: Value(performedAt),
          createdAt: Value(existingWorkout?.createdAt ?? now),
          updatedAt: Value(now),
          isDeleted: const Value(false),
          syncStatus: const Value(SyncStatus.pending),
        );

        final exerciseCompanions = <WorkoutExercisesCompanion>[];
        for (var i = 0; i < exercises.length; i++) {
          final item = exercises[i];
          exerciseCompanions.add(
            WorkoutExercisesCompanion(
              id: Value(item.id ?? _uuid.v4()),
              userId: Value(userId),
              workoutId: Value(workoutId),
              name: Value(item.name.trim()),
              exerciseType: Value(item.exerciseType),
              sets: Value(item.sets),
              reps: Value(item.reps),
              weightKg: Value(item.weightKg),
              distanceKm: Value(item.distanceKm),
              durationMin: Value(item.durationMin),
              holdSeconds: Value(item.holdSeconds),
              addedWeightKg: Value(item.addedWeightKg),
              orderIndex: Value(i),
              createdAt: Value(item.createdAt ?? now),
              updatedAt: Value(now),
              isDeleted: const Value(false),
              syncStatus: const Value(SyncStatus.pending),
            ),
          );
        }

        await _workoutDao.saveWorkoutWithExercises(
          workout: workoutCompanion,
          exercisesToUpsert: exerciseCompanions,
          exerciseIdsToDelete: removedExerciseIds,
          timestamp: now,
        );
        return workoutId;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save workout locally.',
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
            sets: Value(sets),
            reps: Value(reps),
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

/// Input payload for saving an exercise inside [WorkoutRepository.saveWorkoutWithExercises].
class WorkoutExerciseInput {
  const WorkoutExerciseInput({
    this.id,
    this.createdAt,
    required this.name,
    this.exerciseType = ExerciseType.strength,
    this.sets = 0,
    this.reps = 0,
    this.weightKg = 0.0,
    this.distanceKm,
    this.durationMin,
    this.holdSeconds,
    this.addedWeightKg,
  });

  final String? id;
  final DateTime? createdAt;
  final String name;
  final ExerciseType exerciseType;
  final int sets;
  final int reps;
  final double weightKg;
  final double? distanceKm;
  final double? durationMin;
  final int? holdSeconds;
  final double? addedWeightKg;
}
