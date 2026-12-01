import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../local/app_database.dart';
import '../local/daos/workout_dao.dart';

/// Offline-first repository for workouts.
///
/// Reads always stream from Drift; writes commit to Drift immediately with
/// `syncStatus = 'pending'` so the UI never blocks on network availability.
class WorkoutRepository {
  WorkoutRepository(
    this._workoutDao, {
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final WorkoutDao _workoutDao;
  final Uuid _uuid;

  Stream<List<Workout>> watchWorkouts(String userId) {
    return _workoutDao.watchActiveWorkouts(userId);
  }

  Future<void> addWorkout({
    required String userId,
    required String title,
    required String category,
    required int durationMinutes,
    required int caloriesBurned,
    required DateTime performedAt,
    String? notes,
  }) async {
    final now = DateTime.now();
    await _workoutDao.upsertWorkout(
      WorkoutsCompanion.insert(
        id: _uuid.v4(),
        userId: userId,
        title: title.trim(),
        category: category.trim(),
        durationMinutes: durationMinutes,
        caloriesBurned: caloriesBurned,
        performedAt: performedAt,
        notes: Value(notes?.trim()),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> softDeleteWorkout(Workout workout) async {
    await _workoutDao.upsertWorkout(
      WorkoutsCompanion(
        id: Value(workout.id),
        userId: Value(workout.userId),
        title: Value(workout.title),
        category: Value(workout.category),
        durationMinutes: Value(workout.durationMinutes),
        caloriesBurned: Value(workout.caloriesBurned),
        performedAt: Value(workout.performedAt),
        notes: Value(workout.notes),
        createdAt: Value(workout.createdAt),
        updatedAt: Value(DateTime.now()),
        isDeleted: const Value(true),
        syncStatus: const Value('pending'),
      ),
    );
  }
}
