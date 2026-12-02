import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/habits_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for daily habit completions and streaks.
class HabitRepository {
  HabitRepository(
    this._habitsDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final HabitsDao _habitsDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<HabitCompletion>> watchHabitCompletions(String userId) {
    return _habitsDao.watchHabitCompletions(userId);
  }

  Stream<List<HabitCompletion>> watchHabitCompletionsForDay(
    String userId,
    DateTime day,
  ) {
    return _habitsDao.watchHabitCompletionsInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<Result<String>> markCompleted({
    required String userId,
    required String habitKey,
    required DateTime date,
  }) {
    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _habitsDao.insertHabitCompletion(
          HabitCompletionsCompanion.insert(
            id: id,
            userId: userId,
            habitKey: habitKey.trim(),
            date: date,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save habit completion locally.',
    );
  }

  Future<Result<void>> deleteCompletion(String completionId) {
    return guardLocalWrite(
      write: () => _habitsDao.softDeleteHabitCompletion(completionId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to remove habit completion locally.',
    );
  }
}
