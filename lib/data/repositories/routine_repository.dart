import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/workout_templates.dart';
import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/weekly_plan_dao.dart';
import '../local/daos/workout_dao.dart';
import '../local/tables.dart';
import 'repository_helpers.dart';

/// Offline-first repository for reusable workout routines (stored in [Workouts]
/// with `isRoutine = true`).
class RoutineRepository {
  RoutineRepository(
    this._workoutDao, {
    this.weeklyPlanDao,
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final WorkoutDao _workoutDao;
  final WeeklyPlanDao? weeklyPlanDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<Workout>> watchRoutines(String userId) {
    return _workoutDao.watchRoutines(userId);
  }

  Future<List<WorkoutExercise>> getExercises(String userId, String routineId) {
    return _workoutDao.watchExercisesForWorkout(userId, routineId).first;
  }

  /// Clones an existing [source] workout and its [exercises] into a reusable routine.
  Future<Result<String>> saveAsRoutine({
    required Workout source,
    required List<WorkoutExercise> exercises,
    String? customName,
  }) async {
    final name = (customName ?? source.name).trim();
    if (name.length < 2) {
      return const Failure<String>(
        ValidationException('Routine name must be at least 2 characters.'),
      );
    }
    return _cloneWorkoutAndExercises(
      userId: source.userId,
      name: name,
      type: source.type,
      durationMin: source.durationMin,
      notes: source.notes,
      exercises: exercises,
      isRoutine: true,
    );
  }

  Future<Result<void>> renameRoutine(Workout routine, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.length < 2 || trimmed.length > 50) {
      return const Failure<void>(
        ValidationException('Routine name must be 2–50 characters.'),
      );
    }
    return guardLocalWrite(
      write: () => _workoutDao.updateWorkout(
        WorkoutsCompanion(
          id: Value(routine.id),
          userId: Value(routine.userId),
          name: Value(trimmed),
          type: Value(routine.type),
          durationMin: Value(routine.durationMin),
          notes: Value(routine.notes),
          performedAt: Value(routine.performedAt),
          isRoutine: const Value(true),
          createdAt: Value(routine.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(routine.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to rename routine.',
    );
  }

  Future<Result<String>> duplicateRoutine(
    Workout routine,
    List<WorkoutExercise> exercises,
  ) {
    return _cloneWorkoutAndExercises(
      userId: routine.userId,
      name: '${routine.name} (Copy)',
      type: routine.type,
      durationMin: routine.durationMin,
      notes: routine.notes,
      exercises: exercises,
      isRoutine: true,
    );
  }

  Future<Result<void>> deleteRoutine(String userId, String routineId) {
    return guardLocalWrite(
      write: () async {
        await _workoutDao.softDeleteWorkout(routineId);
        await weeklyPlanDao?.clearRoutineReferences(userId, routineId);
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete routine.',
    );
  }

  Future<Result<void>> restoreRoutine(String routineId) {
    return guardLocalWrite(
      write: () => _workoutDao.restoreWorkout(routineId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore routine.',
    );
  }

  /// Creates a new logged workout (`isRoutine = false`) from [routine] and
  /// returns its new `workoutId` so the UI can open `/workouts/:id/session`.
  Future<Result<String>> startWorkoutFromRoutine(
    Workout routine,
    List<WorkoutExercise> exercises,
  ) {
    return _cloneWorkoutAndExercises(
      userId: routine.userId,
      name: routine.name,
      type: routine.type,
      durationMin: routine.durationMin,
      notes: routine.notes,
      exercises: exercises,
      isRoutine: false,
    );
  }

  /// Creates a new logged workout from a built-in [WorkoutTemplate] and
  /// returns its `workoutId` so the UI can open `/workouts/:id/session`.
  Future<Result<String>> startWorkoutFromTemplate(
    String userId,
    WorkoutTemplate template,
  ) {
    final workoutId = _uuid.v4();
    final now = DateTime.now();
    final companions = [
      for (var i = 0; i < template.exercises.length; i++)
        WorkoutExercisesCompanion.insert(
          id: _uuid.v4(),
          userId: userId,
          workoutId: workoutId,
          name: template.exercises[i].name,
          exerciseType: Value(template.exercises[i].type),
          sets: Value(template.exercises[i].sets),
          reps: Value(template.exercises[i].reps),
          weightKg: Value(template.exercises[i].weightKg),
          distanceKm: Value(template.exercises[i].distanceKm),
          durationMin: Value(template.exercises[i].durationMin),
          holdSeconds: Value(template.exercises[i].holdSeconds),
          addedWeightKg: Value(template.exercises[i].addedWeightKg),
          orderIndex: Value(i),
          createdAt: now,
          updatedAt: now,
          syncStatus: const Value(SyncStatus.pending),
        ),
    ];

    return guardLocalWrite(
      write: () async {
        await _workoutDao.saveWorkoutWithExercises(
          workout: WorkoutsCompanion.insert(
            id: workoutId,
            userId: userId,
            name: template.title,
            type: template.type,
            durationMin: template.estimatedDurationMin,
            performedAt: now,
            isRoutine: const Value(false),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
          exercisesToUpsert: companions,
          exerciseIdsToDelete: const [],
          timestamp: now,
        );
        return workoutId;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to start template workout.',
    );
  }

  Future<Result<String>> _cloneWorkoutAndExercises({
    required String userId,
    required String name,
    required WorkoutType type,
    required int durationMin,
    required String? notes,
    required List<WorkoutExercise> exercises,
    required bool isRoutine,
  }) {
    final newId = _uuid.v4();
    final now = DateTime.now();
    final clonedExercises = [
      for (var i = 0; i < exercises.length; i++)
        WorkoutExercisesCompanion.insert(
          id: _uuid.v4(),
          userId: userId,
          workoutId: newId,
          name: exercises[i].name,
          exerciseType: Value(exercises[i].exerciseType),
          sets: Value(exercises[i].sets),
          reps: Value(exercises[i].reps),
          weightKg: Value(exercises[i].weightKg),
          distanceKm: Value(exercises[i].distanceKm),
          durationMin: Value(exercises[i].durationMin),
          holdSeconds: Value(exercises[i].holdSeconds),
          addedWeightKg: Value(exercises[i].addedWeightKg),
          orderIndex: Value(i),
          createdAt: now,
          updatedAt: now,
          syncStatus: const Value(SyncStatus.pending),
        ),
    ];

    return guardLocalWrite(
      write: () async {
        await _workoutDao.saveWorkoutWithExercises(
          workout: WorkoutsCompanion.insert(
            id: newId,
            userId: userId,
            name: name,
            type: type,
            durationMin: durationMin,
            notes: Value(notes),
            performedAt: now,
            isRoutine: Value(isRoutine),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
          exercisesToUpsert: clonedExercises,
          exerciseIdsToDelete: const [],
          timestamp: now,
        );
        return newId;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage:
          isRoutine ? 'Unable to save routine.' : 'Unable to start routine.',
    );
  }
}
