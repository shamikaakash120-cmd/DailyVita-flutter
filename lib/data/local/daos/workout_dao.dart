import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'workout_dao.g.dart';

/// Data Access Object for local workout queries and pending sync lookups.
@DriftAccessor(tables: [Workouts])
class WorkoutDao extends DatabaseAccessor<AppDatabase> with _$WorkoutDaoMixin {
  WorkoutDao(super.db);

  Stream<List<Workout>> watchActiveWorkouts(String userId) {
    return (select(workouts)
          ..where((t) => t.userId.equals(userId) & t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.performedAt)]))
        .watch();
  }

  Future<List<Workout>> getPendingSync(String userId) {
    return (select(workouts)
          ..where(
            (t) => t.userId.equals(userId) & t.syncStatus.equals('pending'),
          ))
        .get();
  }

  Future<void> upsertWorkout(WorkoutsCompanion entry) {
    return into(workouts).insertOnConflictUpdate(entry);
  }

  Future<void> markSynced(String id) {
    return (update(workouts)..where((t) => t.id.equals(id))).write(
      const WorkoutsCompanion(syncStatus: Value('synced')),
    );
  }
}
