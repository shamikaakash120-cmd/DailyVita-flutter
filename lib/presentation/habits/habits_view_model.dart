import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../data/local/app_database.dart';
import '../../data/repositories/habit_repository.dart';
import '../../providers/app_providers.dart';

/// Display summary for one derived daily habit row.
class HabitSummary {
  const HabitSummary({
    required this.habitKey,
    required this.title,
    required this.doneToday,
    required this.streakDays,
    required this.last7Days,
  });

  final String habitKey;
  final String title;
  final bool doneToday;
  final int streakDays;
  final List<bool> last7Days;
}

/// Immutable UI state for [HabitsScreen].
class HabitsState {
  const HabitsState({
    required this.waterGlasses,
    required this.waterGoal,
    required this.sleepLog,
    required this.sleepGoal,
    required this.habits,
  });

  final int waterGlasses;
  final int waterGoal;
  final SleepLog? sleepLog;
  final double sleepGoal;
  final List<HabitSummary> habits;

  bool get isWaterGoalReached => waterGoal > 0 && waterGlasses >= waterGoal;
}

/// Pure mapper and stream coordinator for [HabitsScreen].
class HabitsViewModel {
  const HabitsViewModel._();

  static HabitsState buildState({
    required List<WaterLog> waterLogs,
    required List<SleepLog> sleepLogs,
    required UserGoal? goals,
    required List<Workout> workouts,
    required List<Meal> meals,
    required List<HabitCompletion> completions,
    required DateTime now,
  }) {
    final waterGoal = goals?.waterGoal ?? 8;
    final sleepGoal = goals?.sleepGoal ?? 8.0;
    final waterGlasses = waterLogs.fold<int>(0, (sum, w) => sum + w.glasses);
    final sleepLog = sleepLogs.isEmpty ? null : sleepLogs.first;

    final waterDone = waterGoal > 0 && waterGlasses >= waterGoal;
    final workoutDone =
        workouts.any((w) => AppDateUtils.isSameDay(w.performedAt, now));
    final mealsDone = meals.length >= 3;

    final today = AppDateUtils.startOfDay(now);

    int effectiveStreak(String key, bool done) {
      final completedDays = completions
          .where((c) => !c.isDeleted && c.habitKey == key)
          .map((c) => AppDateUtils.startOfDay(c.date))
          .toSet();
      if (done) {
        completedDays.add(today);
      } else {
        completedDays.remove(today);
      }
      if (completedDays.isEmpty) return 0;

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

    return HabitsState(
      waterGlasses: waterGlasses,
      waterGoal: waterGoal,
      sleepLog: sleepLog,
      sleepGoal: sleepGoal,
      habits: [
        HabitSummary(
          habitKey: HabitKeys.water,
          title: 'Drink $waterGoal glasses',
          doneToday: waterDone,
          streakDays: effectiveStreak(HabitKeys.water, waterDone),
          last7Days: HabitRepository.last7DaysStatus(
            completions,
            HabitKeys.water,
            todayOverride: waterDone,
            now: now,
          ),
        ),
        HabitSummary(
          habitKey: HabitKeys.workout,
          title: 'Workout',
          doneToday: workoutDone,
          streakDays: effectiveStreak(HabitKeys.workout, workoutDone),
          last7Days: HabitRepository.last7DaysStatus(
            completions,
            HabitKeys.workout,
            todayOverride: workoutDone,
            now: now,
          ),
        ),
        HabitSummary(
          habitKey: HabitKeys.meals,
          title: 'Log all meals',
          doneToday: mealsDone,
          streakDays: effectiveStreak(HabitKeys.meals, mealsDone),
          last7Days: HabitRepository.last7DaysStatus(
            completions,
            HabitKeys.meals,
            todayOverride: mealsDone,
            now: now,
          ),
        ),
      ],
    );
  }
}

final StreamProvider<HabitsState> habitsStateProvider =
    StreamProvider<HabitsState>(
  retry: (_, _) => null,
  (ref) {
    final userId = ref.watch(currentUserIdProvider);
    final now = DateTime.now();

    if (userId == null) {
      return Stream<HabitsState>.value(
        HabitsViewModel.buildState(
          waterLogs: const [],
          sleepLogs: const [],
          goals: null,
          workouts: const [],
          meals: const [],
          completions: const [],
          now: now,
        ),
      );
    }

    final habitRepo = ref.watch(habitRepositoryProvider);

    return _combineSix<
        List<WaterLog>,
        List<SleepLog>,
        UserGoal?,
        List<Workout>,
        List<Meal>,
        List<HabitCompletion>,
        HabitsState>(
      ref.watch(hydrationRepositoryProvider).watchWaterLogsForDay(userId, now),
      ref.watch(sleepRepositoryProvider).watchSleepLogsForDay(userId, now),
      ref.watch(goalsRepositoryProvider).watchGoals(userId),
      ref.watch(workoutRepositoryProvider).watchWorkouts(userId),
      ref.watch(mealRepositoryProvider).watchMealsForDay(userId, now),
      habitRepo.watchHabitCompletions(userId),
      (waterLogs, sleepLogs, goals, workouts, meals, completions) {
        final state = HabitsViewModel.buildState(
          waterLogs: waterLogs,
          sleepLogs: sleepLogs,
          goals: goals,
          workouts: workouts,
          meals: meals,
          completions: completions,
          now: now,
        );

        // Persist derived completion changes in Drift when they differ.
        final today = AppDateUtils.startOfDay(now);
        final todayKeys = completions
            .where((c) => !c.isDeleted && AppDateUtils.isSameDay(c.date, today))
            .map((c) => c.habitKey)
            .toSet();
        final needsSync = state.habits.any(
          (h) => h.doneToday != todayKeys.contains(h.habitKey),
        );
        if (needsSync) {
          unawaited(
            habitRepo.syncDerivedCompletions(
              userId: userId,
              day: now,
              derivedDoneByKey: {
                for (final h in state.habits) h.habitKey: h.doneToday,
              },
            ),
          );
        }

        return state;
      },
    );
  },
);

class HabitsActions {
  const HabitsActions(this._ref);

  final Ref _ref;

  Future<Result<String>?> addWaterGlass() async {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return null;
    return _ref.read(hydrationRepositoryProvider).logWater(
          userId: userId,
          glasses: 1,
          loggedAt: DateTime.now(),
        );
  }

  Future<Result<String?>?> removeLatestGlass() async {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return null;
    return _ref
        .read(hydrationRepositoryProvider)
        .removeLatestGlassForDay(userId, DateTime.now());
  }

  Future<Result<void>> restoreWaterLog(String logId) {
    return _ref.read(hydrationRepositoryProvider).restoreWaterLog(logId);
  }

  Future<Result<void>> deleteWaterLog(String logId) {
    return _ref.read(hydrationRepositoryProvider).deleteWaterLog(logId);
  }

  Future<Result<String>?> saveSleep({
    required double hours,
    required DateTime date,
  }) async {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return null;
    return _ref.read(sleepRepositoryProvider).saveSleepForDay(
          userId: userId,
          hours: hours,
          date: date,
        );
  }

  Future<Result<void>> deleteSleep(String logId) {
    return _ref.read(sleepRepositoryProvider).deleteSleepLog(logId);
  }

  Future<void> syncNow() async {
    if (_ref.read(currentUserIdProvider) == null) return;
    await _ref.read(syncServiceProvider).syncNow();
  }
}

final Provider<HabitsActions> habitsActionsProvider =
    Provider<HabitsActions>((ref) => HabitsActions(ref));

Stream<R> _combineSix<A, B, C, D, E, F, R>(
  Stream<A> sA,
  Stream<B> sB,
  Stream<C> sC,
  Stream<D> sD,
  Stream<E> sE,
  Stream<F> sF,
  R Function(A, B, C, D, E, F) combiner,
) {
  late StreamController<R> controller;
  final subs = <StreamSubscription<dynamic>>[];

  A? latestA;
  B? latestB;
  C? latestC;
  D? latestD;
  E? latestE;
  F? latestF;
  var hasA = false;
  var hasB = false;
  var hasC = false;
  var hasD = false;
  var hasE = false;
  var hasF = false;

  void tryEmit() {
    if (hasA && hasB && hasC && hasD && hasE && hasF && !controller.isClosed) {
      controller.add(
        combiner(
          latestA as A,
          latestB as B,
          latestC as C,
          latestD as D,
          latestE as E,
          latestF as F,
        ),
      );
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subs.addAll([
        sA.listen((v) {
          latestA = v;
          hasA = true;
          tryEmit();
        }, onError: controller.addError),
        sB.listen((v) {
          latestB = v;
          hasB = true;
          tryEmit();
        }, onError: controller.addError),
        sC.listen((v) {
          latestC = v;
          hasC = true;
          tryEmit();
        }, onError: controller.addError),
        sD.listen((v) {
          latestD = v;
          hasD = true;
          tryEmit();
        }, onError: controller.addError),
        sE.listen((v) {
          latestE = v;
          hasE = true;
          tryEmit();
        }, onError: controller.addError),
        sF.listen((v) {
          latestF = v;
          hasF = true;
          tryEmit();
        }, onError: controller.addError),
      ]);
    },
    onCancel: () async {
      for (final sub in subs) {
        await sub.cancel();
      }
      subs.clear();
    },
  );

  return controller.stream;
}
