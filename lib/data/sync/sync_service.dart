import 'package:connectivity_plus/connectivity_plus.dart';

import '../../core/errors/app_exception.dart';
import '../local/daos/workout_dao.dart';
import '../models/workout_model.dart';
import '../remote/firestore_workout_source.dart';

/// Coordinates background and manual synchronization between Drift and Firestore.
class SyncService {
  SyncService(
    this._workoutDao,
    this._remoteWorkouts, {
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  final WorkoutDao _workoutDao;
  final FirestoreWorkoutSource _remoteWorkouts;
  final Connectivity _connectivity;

  Future<bool> get isOnline async {
    final results = await _connectivity.checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Pushes all pending local records for [userId] when connectivity is available.
  Future<int> syncPendingForUser(String userId) async {
    if (!await isOnline) {
      throw const NetworkException();
    }

    try {
      final pendingWorkouts = await _workoutDao.getPendingSync(userId);
      for (final workout in pendingWorkouts) {
        await _remoteWorkouts.upsert(WorkoutModel.fromDrift(workout).toMap());
        await _workoutDao.markSynced(workout.id);
      }
      return pendingWorkouts.length;
    } catch (error) {
      throw SyncException(
        'Sync paused. We will retry when you are back online.',
        error,
      );
    }
  }
}
