import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/user_goals_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for per-user daily health goals.
class GoalsRepository {
  GoalsRepository(
    this._userGoalsDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final UserGoalsDao _userGoalsDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<UserGoal?> watchGoals(String userId) {
    return _userGoalsDao.watchUserGoal(userId);
  }

  Future<Result<String>> saveGoals({
    required String userId,
    UserGoal? existing,
    required int calorieGoal,
    required int waterGoal,
    required double sleepGoal,
    double? bodyWeightKg,
    bool updateBodyWeight = false,
  }) {
    final id = existing?.id ?? _uuid.v4();
    final now = DateTime.now();
    final effectiveBodyWeight =
        updateBodyWeight ? bodyWeightKg : (bodyWeightKg ?? existing?.bodyWeightKg);
    return guardLocalWrite(
      write: () async {
        await _userGoalsDao.updateUserGoal(
          UserGoalsCompanion(
            id: Value(id),
            userId: Value(userId),
            calorieGoal: Value(calorieGoal),
            waterGoal: Value(waterGoal),
            sleepGoal: Value(sleepGoal),
            bodyWeightKg: Value(effectiveBodyWeight),
            createdAt: Value(existing?.createdAt ?? now),
            updatedAt: Value(now),
            isDeleted: const Value(false),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save daily goals locally.',
    );
  }

  Future<Result<void>> deleteGoals(String goalId) {
    return guardLocalWrite(
      write: () => _userGoalsDao.softDeleteUserGoal(goalId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete daily goals locally.',
    );
  }
}
