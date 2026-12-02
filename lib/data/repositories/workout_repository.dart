import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/workout_dao.dart';
import '../local/tables.dart';

/// Offline-first repository for workouts.
///
/// Reads always stream from Drift; writes commit to Drift immediately with
/// `syncStatus = SyncStatus.pending` so the UI never blocks on network availability.
class WorkoutRepository {
  WorkoutRepository(
    this._workoutDao, {
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final WorkoutDao _workoutDao;
  final Uuid _uuid;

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

  Future<void> addWorkout({
    required String userId,
    required String name,
    required WorkoutType type,
    required int durationMin,
    required DateTime performedAt,
    String? notes,
  }) async {
    final now = DateTime.now();
    await _workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: _uuid.v4(),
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
  }

  Future<void> softDeleteWorkout(String workoutId) {
    return _workoutDao.softDeleteWorkout(workoutId);
  }
}
