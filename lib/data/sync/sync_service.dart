import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/error_mapper.dart';
import '../../core/errors/error_messages.dart';
import '../../core/utils/app_logger.dart';
import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../models/body_metric_model.dart';
import '../models/custom_food_model.dart';
import '../models/habit_completion_model.dart';
import '../models/meal_model.dart';
import '../models/mood_entry_model.dart';
import '../models/planned_meal_model.dart';
import '../models/set_log_model.dart';
import '../models/sleep_log_model.dart';
import '../models/weekly_plan_model.dart';
import '../models/user_goal_model.dart';
import '../models/water_log_model.dart';
import '../models/workout_exercise_model.dart';
import '../models/workout_model.dart';
import '../remote/firestore_body_metric_source.dart';
import '../remote/firestore_custom_food_source.dart';
import '../remote/firestore_goals_source.dart';
import '../remote/firestore_habit_completion_source.dart';
import '../remote/firestore_meal_source.dart';
import '../remote/firestore_mood_entry_source.dart';
import '../remote/firestore_planned_meal_source.dart';
import '../remote/firestore_set_log_source.dart';
import '../remote/firestore_sleep_log_source.dart';
import '../remote/firestore_weekly_plan_source.dart';
import '../remote/firestore_water_log_source.dart';
import '../remote/firestore_workout_exercise_source.dart';
import '../remote/firestore_workout_source.dart';

/// Lifecycle status of the offline-first sync engine.
enum SyncStatusPhase {
  idle,
  syncing,
  offline,
  error,
}

/// Observable state exposed to the UI (e.g., [VitaSyncChip]).
class SyncState {
  const SyncState({
    this.status = SyncStatusPhase.idle,
    this.pendingCount = 0,
    this.failedCount = 0,
    this.lastSyncedAt,
    this.lastError,
    this.sessionExpired = false,
  });

  final SyncStatusPhase status;
  final int pendingCount;
  final int failedCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final bool sessionExpired;

  SyncState copyWith({
    SyncStatusPhase? status,
    int? pendingCount,
    int? failedCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool? sessionExpired,
    bool clearError = false,
  }) {
    return SyncState(
      status: status ?? this.status,
      pendingCount: pendingCount ?? this.pendingCount,
      failedCount: failedCount ?? this.failedCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
      sessionExpired: sessionExpired ?? this.sessionExpired,
    );
  }
}

/// Coordinates bidirectional offline-first sync between Drift and Firestore.
///
/// - Writes always land in Drift first (`pending`).
/// - Push uploads `pending` / `failed` rows with exponential backoff (max 5).
/// - Pull fetches documents changed since `lastSyncedAt` and applies
///   last-write-wins using `updatedAt`.
class SyncService {
  SyncService({
    required AppDatabase database,
    required this._workoutSource,
    required this._exerciseSource,
    required this._mealSource,
    required this._waterSource,
    required this._sleepSource,
    required this._moodSource,
    required this._habitSource,
    required this._goalsSource,
    this.bodyMetricSource,
    this.setLogSource,
    this.weeklyPlanSource,
    this.plannedMealSource,
    this.customFoodSource,
    required this._currentUserId,
    this._prefs,
    Connectivity? connectivity,
    Future<void> Function(Duration)? delay,
    this.maxRetryAttempts = 5,
    this.baseBackoff = const Duration(milliseconds: 400),
    this.onStateChanged,
  })  : _db = database,
        _connectivity = connectivity ?? Connectivity(),
        _delay = delay ?? Future<void>.delayed;

  final AppDatabase _db;
  final FirestoreWorkoutSource _workoutSource;
  final FirestoreWorkoutExerciseSource _exerciseSource;
  final FirestoreMealSource _mealSource;
  final FirestoreWaterLogSource _waterSource;
  final FirestoreSleepLogSource _sleepSource;
  final FirestoreMoodEntrySource _moodSource;
  final FirestoreHabitCompletionSource _habitSource;
  final FirestoreGoalsSource _goalsSource;
  final FirestoreBodyMetricSource? bodyMetricSource;
  final FirestoreSetLogSource? setLogSource;
  final FirestoreWeeklyPlanSource? weeklyPlanSource;
  final FirestorePlannedMealSource? plannedMealSource;
  final FirestoreCustomFoodSource? customFoodSource;
  final String? Function() _currentUserId;
  final SharedPreferences? _prefs;
  final Connectivity _connectivity;
  final Future<void> Function(Duration) _delay;
  final int maxRetryAttempts;
  final Duration baseBackoff;
  final void Function(SyncState state)? onStateChanged;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isSyncing = false;
  bool _hadRecordFailure = false;
  SyncState _state = const SyncState();

  SyncState get state => _state;

  static String _lastSyncedKey(String userId) =>
      'daily_vita_last_synced_$userId';

  void _emit(SyncState next) {
    _state = next;
    onStateChanged?.call(next);
  }

  /// Starts listening for connectivity transitions and triggers initial sync.
  void start() {
    _connectivitySub ??= _connectivity.onConnectivityChanged.listen((results) {
      final online = _hasNetwork(results);
      if (!online) {
        _emit(_state.copyWith(status: SyncStatusPhase.offline));
        return;
      }
      unawaited(syncNow());
    });
    unawaited(syncNow());
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  Future<bool> get isOnline async {
    final results = await _connectivity.checkConnectivity();
    return _hasNetwork(results);
  }

  bool _hasNetwork(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Refreshes `pendingCount` and `failedCount` from local Drift tables for the active user.
  Future<int> refreshPendingCount() async {
    final userId = _currentUserId();
    if (userId == null || userId.isEmpty) {
      _emit(_state.copyWith(pendingCount: 0, failedCount: 0));
      return 0;
    }

    final counts = await Future.wait<(int, int)>([
      _countPendingAndFailed(_db.workoutDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.workoutDao.getUnsyncedExercises(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.mealsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.waterLogsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.sleepLogsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.moodEntriesDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.habitsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.userGoalsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.bodyMetricsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.setLogsDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.weeklyPlanDao.getUnsynced(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.plannedMealsDao.getPendingSync(userId), (r) => r.syncStatus),
      _countPendingAndFailed(_db.customFoodsDao.getPendingSync(userId), (r) => r.syncStatus),
    ]);

    var pendingTotal = 0;
    var failedTotal = 0;
    for (final c in counts) {
      pendingTotal += c.$1;
      failedTotal += c.$2;
    }
    _emit(
      _state.copyWith(
        pendingCount: pendingTotal,
        failedCount: failedTotal,
      ),
    );
    return pendingTotal;
  }

  Future<(int, int)> _countPendingAndFailed<T>(
    Future<List<T>> futureRows,
    SyncStatus Function(T) statusOf,
  ) async {
    final rows = await futureRows;
    var failed = 0;
    for (final row in rows) {
      if (statusOf(row) == SyncStatus.failed) failed++;
    }
    return (rows.length, failed);
  }

  /// Resets all `failed` local rows back to `pending` and triggers a sync.
  Future<void> retryFailedItems() async {
    final userId = _currentUserId();
    if (userId == null || userId.isEmpty) return;

    Future<void> resetTable(dynamic table) async {
      await (_db.update(table)
            ..where(
              (dynamic t) =>
                  t.userId.equals(userId) &
                  t.syncStatus.equals(SyncStatus.failed.name),
            ))
          .write(
        const RawValuesInsertable({
          'sync_status': Variable('pending'),
        }),
      );
    }

    await Future.wait([
      resetTable(_db.workouts),
      resetTable(_db.workoutExercises),
      resetTable(_db.meals),
      resetTable(_db.waterLogs),
      resetTable(_db.sleepLogs),
      resetTable(_db.moodEntries),
      resetTable(_db.habitCompletions),
      resetTable(_db.userGoals),
      resetTable(_db.bodyMetrics),
      resetTable(_db.setLogs),
      resetTable(_db.weeklyPlans),
      resetTable(_db.plannedMeals),
      resetTable(_db.customFoods),
    ]);
    await syncNow();
  }

  /// Runs a full PUSH -> PULL cycle if signed in, online, and not already syncing.
  Future<void> syncNow() async {
    final userId = _currentUserId();
    if (userId == null || userId.isEmpty) return;
    if (_isSyncing || _state.sessionExpired) return;

    _isSyncing = true;
    _hadRecordFailure = false;
    try {
      final pendingBefore = await refreshPendingCount();
      if (!await isOnline) {
        _emit(
          _state.copyWith(
            status: SyncStatusPhase.offline,
            pendingCount: pendingBefore,
          ),
        );
        return;
      }

      _emit(
        _state.copyWith(
          status: SyncStatusPhase.syncing,
          pendingCount: pendingBefore,
          clearError: true,
        ),
      );

      await _pushAll(userId);
      await _pullAll(userId);

      final now = DateTime.now().toUtc();
      await _prefs?.setString(_lastSyncedKey(userId), now.toIso8601String());

      final pendingAfter = await refreshPendingCount();
      _emit(
        _state.copyWith(
          status: _hadRecordFailure ? SyncStatusPhase.error : SyncStatusPhase.idle,
          pendingCount: pendingAfter,
          lastSyncedAt: now,
          lastError: _hadRecordFailure ? ErrorMessages.syncPaused : null,
          clearError: !_hadRecordFailure,
        ),
      );
    } catch (error, stack) {
      final failure = ErrorMapper.map(error, stack);
      final isSessionExpired =
          failure is AuthFailure || failure is PermissionFailure;
      AppLogger.instance.warning('SyncService.syncNow', failure.message, error);
      final pendingAfter = await refreshPendingCount();
      _emit(
        _state.copyWith(
          status: SyncStatusPhase.error,
          pendingCount: pendingAfter,
          lastError:
              isSessionExpired ? ErrorMessages.sessionExpired : failure.message,
          sessionExpired: isSessionExpired,
        ),
      );
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _pushAll(String userId) async {
    await _pushTable<Workout>(
      fetchUnsynced: () => _db.workoutDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => WorkoutModel.fromDrift(row).toMap(),
      upsertRemote: _workoutSource.upsert,
      markSynced: _db.workoutDao.markSynced,
      markFailed: _db.workoutDao.markFailed,
    );
    await _pushTable<WorkoutExercise>(
      fetchUnsynced: () => _db.workoutDao.getUnsyncedExercises(userId),
      idOf: (row) => row.id,
      toMap: (row) => WorkoutExerciseModel.fromDrift(row).toMap(),
      upsertRemote: _exerciseSource.upsert,
      markSynced: _db.workoutDao.markExerciseSynced,
      markFailed: _db.workoutDao.markExerciseFailed,
    );
    await _pushTable<Meal>(
      fetchUnsynced: () => _db.mealsDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => MealModel.fromDrift(row).toMap(),
      upsertRemote: _mealSource.upsert,
      markSynced: _db.mealsDao.markSynced,
      markFailed: _db.mealsDao.markFailed,
    );
    await _pushTable<WaterLog>(
      fetchUnsynced: () => _db.waterLogsDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => WaterLogModel.fromDrift(row).toMap(),
      upsertRemote: _waterSource.upsert,
      markSynced: _db.waterLogsDao.markSynced,
      markFailed: _db.waterLogsDao.markFailed,
    );
    await _pushTable<SleepLog>(
      fetchUnsynced: () => _db.sleepLogsDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => SleepLogModel.fromDrift(row).toMap(),
      upsertRemote: _sleepSource.upsert,
      markSynced: _db.sleepLogsDao.markSynced,
      markFailed: _db.sleepLogsDao.markFailed,
    );
    await _pushTable<MoodEntry>(
      fetchUnsynced: () => _db.moodEntriesDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => MoodEntryModel.fromDrift(row).toMap(),
      upsertRemote: _moodSource.upsert,
      markSynced: _db.moodEntriesDao.markSynced,
      markFailed: _db.moodEntriesDao.markFailed,
    );
    await _pushTable<HabitCompletion>(
      fetchUnsynced: () => _db.habitsDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => HabitCompletionModel.fromDrift(row).toMap(),
      upsertRemote: _habitSource.upsert,
      markSynced: _db.habitsDao.markSynced,
      markFailed: _db.habitsDao.markFailed,
    );
    await _pushTable<UserGoal>(
      fetchUnsynced: () => _db.userGoalsDao.getUnsynced(userId),
      idOf: (row) => row.id,
      toMap: (row) => UserGoalModel.fromDrift(row).toMap(),
      upsertRemote: _goalsSource.upsert,
      markSynced: _db.userGoalsDao.markSynced,
      markFailed: _db.userGoalsDao.markFailed,
    );
    if (bodyMetricSource != null) {
      await _pushTable<BodyMetric>(
        fetchUnsynced: () => _db.bodyMetricsDao.getUnsynced(userId),
        idOf: (row) => row.id,
        toMap: (row) => BodyMetricModel.fromDrift(row).toMap(),
        upsertRemote: bodyMetricSource!.upsert,
        markSynced: _db.bodyMetricsDao.markSynced,
        markFailed: _db.bodyMetricsDao.markFailed,
      );
    }
    if (setLogSource != null) {
      await _pushTable<SetLog>(
        fetchUnsynced: () => _db.setLogsDao.getUnsynced(userId),
        idOf: (row) => row.id,
        toMap: (row) => SetLogModel.fromDrift(row).toMap(),
        upsertRemote: setLogSource!.upsert,
        markSynced: _db.setLogsDao.markSynced,
        markFailed: _db.setLogsDao.markFailed,
      );
    }
    if (weeklyPlanSource != null) {
      await _pushTable<WeeklyPlan>(
        fetchUnsynced: () => _db.weeklyPlanDao.getUnsynced(userId),
        idOf: (row) => row.id,
        toMap: (row) => WeeklyPlanModel.fromDrift(row).toMap(),
        upsertRemote: weeklyPlanSource!.upsert,
        markSynced: _db.weeklyPlanDao.markSynced,
        markFailed: _db.weeklyPlanDao.markFailed,
      );
    }
    if (plannedMealSource != null) {
      await _pushTable<PlannedMeal>(
        fetchUnsynced: () => _db.plannedMealsDao.getPendingSync(userId),
        idOf: (row) => row.id,
        toMap: (row) => PlannedMealModel.fromDrift(row).toMap(),
        upsertRemote: plannedMealSource!.upsert,
        markSynced: _db.plannedMealsDao.markSynced,
        markFailed: _db.plannedMealsDao.markFailed,
      );
    }
    if (customFoodSource != null) {
      await _pushTable<CustomFood>(
        fetchUnsynced: () => _db.customFoodsDao.getPendingSync(userId),
        idOf: (row) => row.id,
        toMap: (row) => CustomFoodModel.fromDrift(row).toMap(),
        upsertRemote: customFoodSource!.upsert,
        markSynced: _db.customFoodsDao.markSynced,
        markFailed: _db.customFoodsDao.markFailed,
      );
    }
  }

  Future<void> _pushTable<T>({
    required Future<List<T>> Function() fetchUnsynced,
    required String Function(T row) idOf,
    required Map<String, dynamic> Function(T row) toMap,
    required Future<void> Function(Map<String, dynamic> data) upsertRemote,
    required Future<void> Function(String id) markSynced,
    required Future<void> Function(String id) markFailed,
  }) async {
    final rows = await fetchUnsynced();
    for (final row in rows) {
      final id = idOf(row);
      await _pushWithRetry(
        id: id,
        payload: toMap(row),
        upsertRemote: upsertRemote,
        markSynced: markSynced,
        markFailed: markFailed,
      );
    }
  }

  /// Retries failed Firestore upserts with exponential backoff up to [maxRetryAttempts].
  ///
  /// - Auth/session expiry aborts sync immediately so the user can re-authenticate.
  /// - Non-retryable per-record failures mark only that record as `failed` and
  ///   continue syncing the remaining records.
  Future<void> _pushWithRetry({
    required String id,
    required Map<String, dynamic> payload,
    required Future<void> Function(Map<String, dynamic> data) upsertRemote,
    required Future<void> Function(String id) markSynced,
    required Future<void> Function(String id) markFailed,
  }) async {
    for (var attempt = 1; attempt <= maxRetryAttempts; attempt++) {
      try {
        await upsertRemote(payload);
        await markSynced(id);
        return;
      } catch (error, stack) {
        final failure = ErrorMapper.map(error, stack);
        if (failure is AuthFailure || failure is PermissionFailure) {
          await markFailed(id);
          throw failure;
        }
        await markFailed(id);
        if (!failure.retryable) {
          _hadRecordFailure = true;
          AppLogger.instance.warning(
            'SyncService',
            'Permanent failure for record $id: ${failure.message}',
          );
          return;
        }
        if (attempt < maxRetryAttempts) {
          final multiplier = 1 << (attempt - 1);
          await _delay(baseBackoff * multiplier);
        } else {
          _hadRecordFailure = true;
          AppLogger.instance.warning(
            'SyncService',
            'Exhausted $maxRetryAttempts retries for record $id',
          );
        }
      }
    }
  }

  DateTime _readLastSyncedAt(String userId) {
    final raw = _prefs?.getString(_lastSyncedKey(userId));
    if (raw != null) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) return parsed.toUtc();
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  Future<void> _pullAll(String userId) async {
    final since = _readLastSyncedAt(userId);

    await _pullCollection<Workout, WorkoutsCompanion>(
      fetchChanged: () => _workoutSource.fetchChangedSince(userId, since),
      fromMap: (map) => WorkoutModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as WorkoutModel).toDrift(),
      getLocalById: _db.workoutDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.workoutDao.updateWorkout,
    );
    await _pullCollection<WorkoutExercise, WorkoutExercisesCompanion>(
      fetchChanged: () => _exerciseSource.fetchChangedSince(userId, since),
      fromMap: (map) => WorkoutExerciseModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as WorkoutExerciseModel).toDrift(),
      getLocalById: _db.workoutDao.getExerciseById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.workoutDao.updateExercise,
    );
    await _pullCollection<Meal, MealsCompanion>(
      fetchChanged: () => _mealSource.fetchChangedSince(userId, since),
      fromMap: (map) => MealModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as MealModel).toDrift(),
      getLocalById: _db.mealsDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.mealsDao.updateMeal,
    );
    await _pullCollection<WaterLog, WaterLogsCompanion>(
      fetchChanged: () => _waterSource.fetchChangedSince(userId, since),
      fromMap: (map) => WaterLogModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as WaterLogModel).toDrift(),
      getLocalById: _db.waterLogsDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.waterLogsDao.updateWaterLog,
    );
    await _pullCollection<SleepLog, SleepLogsCompanion>(
      fetchChanged: () => _sleepSource.fetchChangedSince(userId, since),
      fromMap: (map) => SleepLogModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as SleepLogModel).toDrift(),
      getLocalById: _db.sleepLogsDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.sleepLogsDao.updateSleepLog,
    );
    await _pullCollection<MoodEntry, MoodEntriesCompanion>(
      fetchChanged: () => _moodSource.fetchChangedSince(userId, since),
      fromMap: (map) => MoodEntryModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as MoodEntryModel).toDrift(),
      getLocalById: _db.moodEntriesDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.moodEntriesDao.updateMoodEntry,
    );
    await _pullCollection<HabitCompletion, HabitCompletionsCompanion>(
      fetchChanged: () => _habitSource.fetchChangedSince(userId, since),
      fromMap: (map) => HabitCompletionModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as HabitCompletionModel).toDrift(),
      getLocalById: _db.habitsDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.habitsDao.updateHabitCompletion,
    );
    await _pullCollection<UserGoal, UserGoalsCompanion>(
      fetchChanged: () => _goalsSource.fetchChangedSince(userId, since),
      fromMap: (map) => UserGoalModel.fromMap(map),
      idOf: (m) => m.id,
      updatedAtOf: (m) => m.updatedAt,
      toCompanion: (m) => (m as UserGoalModel).toDrift(),
      getLocalById: _db.userGoalsDao.getById,
      localUpdatedAt: (row) => row.updatedAt,
      upsertLocal: _db.userGoalsDao.updateUserGoal,
    );
    if (bodyMetricSource != null) {
      await _pullCollection<BodyMetric, BodyMetricsCompanion>(
        fetchChanged: () => bodyMetricSource!.fetchChangedSince(userId, since),
        fromMap: (map) => BodyMetricModel.fromMap(map),
        idOf: (m) => m.id,
        updatedAtOf: (m) => m.updatedAt,
        toCompanion: (m) => (m as BodyMetricModel).toDrift(),
        getLocalById: _db.bodyMetricsDao.getById,
        localUpdatedAt: (row) => row.updatedAt,
        upsertLocal: _db.bodyMetricsDao.upsertBodyMetric,
      );
    }
    if (setLogSource != null) {
      await _pullCollection<SetLog, SetLogsCompanion>(
        fetchChanged: () => setLogSource!.fetchChangedSince(userId, since),
        fromMap: (map) => SetLogModel.fromMap(map),
        idOf: (m) => m.id,
        updatedAtOf: (m) => m.updatedAt,
        toCompanion: (m) => (m as SetLogModel).toDrift(),
        getLocalById: _db.setLogsDao.getById,
        localUpdatedAt: (row) => row.updatedAt,
        upsertLocal: _db.setLogsDao.upsertSetLog,
      );
    }
    if (weeklyPlanSource != null) {
      await _pullCollection<WeeklyPlan, WeeklyPlansCompanion>(
        fetchChanged: () => weeklyPlanSource!.fetchChangedSince(userId, since),
        fromMap: (map) => WeeklyPlanModel.fromMap(map),
        idOf: (m) => m.id,
        updatedAtOf: (m) => m.updatedAt,
        toCompanion: (m) => (m as WeeklyPlanModel).toDrift(),
        getLocalById: _db.weeklyPlanDao.getById,
        localUpdatedAt: (row) => row.updatedAt,
        upsertLocal: _db.weeklyPlanDao.upsertDay,
      );
    }
    if (plannedMealSource != null) {
      await _pullCollection<PlannedMeal, PlannedMealsCompanion>(
        fetchChanged: () => plannedMealSource!.fetchChangedSince(userId, since),
        fromMap: (map) => PlannedMealModel.fromMap(map),
        idOf: (m) => m.id,
        updatedAtOf: (m) => m.updatedAt,
        toCompanion: (m) => (m as PlannedMealModel).toDrift(),
        getLocalById: _db.plannedMealsDao.getById,
        localUpdatedAt: (row) => row.updatedAt,
        upsertLocal: _db.plannedMealsDao.upsertFromRemote,
      );
    }
    if (customFoodSource != null) {
      await _pullCollection<CustomFood, CustomFoodsCompanion>(
        fetchChanged: () => customFoodSource!.fetchChangedSince(userId, since),
        fromMap: (map) => CustomFoodModel.fromMap(map),
        idOf: (m) => m.id,
        updatedAtOf: (m) => m.updatedAt,
        toCompanion: (m) => (m as CustomFoodModel).toDrift(),
        getLocalById: _db.customFoodsDao.getById,
        localUpdatedAt: (row) => row.updatedAt,
        upsertLocal: _db.customFoodsDao.upsertFromRemote,
      );
    }
  }

  Future<void> _pullCollection<Row, Companion extends UpdateCompanion<Row>>({
    required Future<List<Map<String, dynamic>>> Function() fetchChanged,
    required dynamic Function(Map<String, dynamic> map) fromMap,
    required String Function(dynamic model) idOf,
    required DateTime Function(dynamic model) updatedAtOf,
    required Companion Function(dynamic model) toCompanion,
    required Future<Row?> Function(String id) getLocalById,
    required DateTime Function(Row row) localUpdatedAt,
    required Future<void> Function(Companion companion) upsertLocal,
  }) async {
    final remoteDocs = await fetchChanged();
    for (final doc in remoteDocs) {
      try {
        final model = fromMap(doc);
        final id = idOf(model);
        if (id.isEmpty) {
          AppLogger.instance.warning(
            'SyncService',
            'Skipping malformed remote document with empty id',
          );
          continue;
        }

        final existing = await getLocalById(id);
        if (existing != null &&
            localUpdatedAt(existing)
                .toUtc()
                .isAfter(updatedAtOf(model).toUtc())) {
          // Last-write-wins: keep the newer local row.
          continue;
        }
        await upsertLocal(toCompanion(model));
      } catch (error) {
        AppLogger.instance.warning(
          'SyncService',
          'Skipping malformed remote document during pull',
          error,
        );
      }
    }
  }
}
