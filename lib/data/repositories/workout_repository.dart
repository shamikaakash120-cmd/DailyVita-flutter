import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/exercise_type.dart';
import '../../domain/workout_session_calculator.dart';
import '../local/app_database.dart';
import '../local/daos/set_logs_dao.dart';
import '../local/daos/workout_dao.dart';
import '../local/tables.dart';
import 'repository_helpers.dart';

/// Offline-first repository for workouts and exercises.
class WorkoutRepository {
  WorkoutRepository(
    this._workoutDao, {
    this.setLogsDao,
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final WorkoutDao _workoutDao;
  final SetLogsDao? setLogsDao;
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

  /// Returns historical last-session sets and all-time PR benchmarks keyed by
  /// normalized (lowercased, trimmed) exercise name.
  Future<Map<String, ({List<SetLog> lastSets, ExerciseBest best})>>
      getExerciseHistory(String userId) async {
    final dao = setLogsDao;
    if (dao == null) return const {};
    final rows = await dao.getAllWithExerciseName(userId);
    if (rows.isEmpty) return const {};

    final byName = <String, List<SetLog>>{};
    for (final row in rows) {
      final key = row.exerciseName.trim().toLowerCase();
      byName.putIfAbsent(key, () => []).add(row.log);
    }

    final result = <String, ({List<SetLog> lastSets, ExerciseBest best})>{};
    for (final entry in byName.entries) {
      final logs = entry.value;
      // Rows are ordered desc by completedAt, asc by setIndex.
      final latestWorkoutId = logs.first.workoutId;
      final lastSets = logs
          .where((l) => l.workoutId == latestWorkoutId)
          .toList()
        ..sort((a, b) => a.setIndex.compareTo(b.setIndex));

      var best = const ExerciseBest();
      for (final log in logs) {
        final w = log.weightKg ?? 0.0;
        final r = log.reps ?? 0;
        final d = log.distanceKm ?? 0.0;
        final sec = log.durationSec ?? 0;
        final oneRm = WorkoutSessionCalculator.epley1RM(w, r);
        final pace = (d > 0 && sec > 0) ? sec / d : null;
        final nextPace = (pace != null &&
                (best.bestPaceSecPerKm == null || pace < best.bestPaceSecPerKm!))
            ? pace
            : best.bestPaceSecPerKm;
        best = best.copyWith(
          maxWeightKg: w > best.maxWeightKg ? w : best.maxWeightKg,
          max1RM: oneRm > best.max1RM ? oneRm : best.max1RM,
          maxReps: r > best.maxReps ? r : best.maxReps,
          maxDistanceKm: d > best.maxDistanceKm ? d : best.maxDistanceKm,
          bestPaceSecPerKm: nextPace,
        );
      }

      result[entry.key] = (lastSets: lastSets, best: best);
    }
    return result;
  }

  /// Atomically saves a completed workout session (updating the workout's
  /// `performedAt` & `durationMin` and inserting all completed [SetLog]s)
  /// inside ONE SQLite transaction.
  Future<Result<void>> saveWorkoutSession({
    required Workout workout,
    required DateTime performedAt,
    required int durationMin,
    required List<SessionSetInput> completedSets,
  }) async {
    if (completedSets.isEmpty) {
      return const Failure(
        ValidationException('Complete at least one set before saving.'),
      );
    }

    final now = DateTime.now();
    final safeDuration = durationMin.clamp(1, 1440);
    final entries = completedSets
        .map(
          (s) => SetLogsCompanion.insert(
            id: _uuid.v4(),
            userId: workout.userId,
            workoutId: workout.id,
            exerciseId: s.exerciseId,
            setIndex: s.setIndex,
            reps: Value(s.reps),
            weightKg: Value(s.weightKg),
            durationSec: Value(s.durationSec),
            distanceKm: Value(s.distanceKm),
            isPersonalBest: Value(s.isPersonalBest),
            completedAt: s.completedAt,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        )
        .toList(growable: false);

    return guardLocalWrite(
      write: () => _workoutDao.saveWorkoutSession(
        workoutUpdate: WorkoutsCompanion(
          id: Value(workout.id),
          userId: Value(workout.userId),
          name: Value(workout.name),
          type: Value(workout.type),
          durationMin: Value(safeDuration),
          notes: Value(workout.notes),
          performedAt: Value(performedAt),
          createdAt: Value(workout.createdAt),
          updatedAt: Value(now),
          isDeleted: Value(workout.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
        setLogEntries: entries,
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save workout session locally.',
    );
  }
}

/// Input payload for a single completed set in [WorkoutRepository.saveWorkoutSession].
class SessionSetInput {
  const SessionSetInput({
    required this.exerciseId,
    required this.setIndex,
    this.reps,
    this.weightKg,
    this.durationSec,
    this.distanceKm,
    this.isPersonalBest = false,
    required this.completedAt,
  });

  final String exerciseId;
  final int setIndex;
  final int? reps;
  final double? weightKg;
  final int? durationSec;
  final double? distanceKm;
  final bool isPersonalBest;
  final DateTime completedAt;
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
