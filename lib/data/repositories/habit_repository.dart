import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/daos/habits_dao.dart';
import 'repository_helpers.dart';

/// Canonical keys for DailyVita's derived daily habits.
class HabitKeys {
  const HabitKeys._();

  static const String water = 'water_goal';
  static const String workout = 'workout_done';
  static const String meals = 'all_meals';
}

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

  /// Synchronizes derived daily habit completions for [day] in Drift so
  /// streaks persist offline and sync to Firestore.
  Future<void> syncDerivedCompletions({
    required String userId,
    required DateTime day,
    required Map<String, bool> derivedDoneByKey,
  }) async {
    final existingForDay = await watchHabitCompletionsForDay(userId, day).first;
    final byKey = <String, HabitCompletion>{};
    for (final item in existingForDay) {
      byKey[item.habitKey] = item;
    }

    for (final entry in derivedDoneByKey.entries) {
      final existing = byKey[entry.key];
      if (entry.value && existing == null) {
        await markCompleted(
          userId: userId,
          habitKey: entry.key,
          date: AppDateUtils.startOfDay(day),
        );
      } else if (!entry.value && existing != null) {
        await deleteCompletion(existing.id);
      }
    }
  }

  /// Calculates consecutive completed days ending today or yesterday for [habitKey].
  static int calculateHabitStreak(
    List<HabitCompletion> completions,
    String habitKey, {
    DateTime? now,
  }) {
    final completedDays = completions
        .where((c) => !c.isDeleted && c.habitKey == habitKey)
        .map((c) => AppDateUtils.startOfDay(c.date))
        .toSet();

    if (completedDays.isEmpty) return 0;

    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));

    var cursor = completedDays.contains(today)
        ? today
        : (completedDays.contains(yesterday) ? yesterday : null);

    var streak = 0;
    while (cursor != null && completedDays.contains(cursor)) {
      streak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Returns a 7-element list (oldest to today) indicating completion per day.
  static List<bool> last7DaysStatus(
    List<HabitCompletion> completions,
    String habitKey, {
    bool? todayOverride,
    DateTime? now,
  }) {
    final completedDays = completions
        .where((c) => !c.isDeleted && c.habitKey == habitKey)
        .map((c) => AppDateUtils.startOfDay(c.date))
        .toSet();

    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    return List<bool>.generate(7, (index) {
      final day = today.subtract(Duration(days: 6 - index));
      if (index == 6 && todayOverride != null) {
        return todayOverride;
      }
      return completedDays.contains(day);
    });
  }
}
