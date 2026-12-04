import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/date_utils.dart';
import '../data/local/app_database.dart';
import '../domain/insight_service.dart';
import '../domain/services/wellness_score_service.dart';
import 'app_providers.dart';

/// Streams today's [WellnessBreakdown] by combining all 6 local Drift streams.
final StreamProvider<WellnessBreakdown> todayWellnessProvider =
    StreamProvider<WellnessBreakdown>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) {
    return Stream<WellnessBreakdown>.value(const WellnessBreakdown.empty());
  }

  final now = DateTime.now();
  final scoreService = ref.watch(wellnessScoreServiceProvider);

  return _combineSix<
      List<Meal>,
      List<WaterLog>,
      List<SleepLog>,
      List<Workout>,
      List<MoodEntry>,
      UserGoal?,
      WellnessBreakdown>(
    ref.watch(mealRepositoryProvider).watchMealsForDay(userId, now),
    ref.watch(hydrationRepositoryProvider).watchWaterLogsForDay(userId, now),
    ref.watch(sleepRepositoryProvider).watchSleepLogsForDay(userId, now),
    ref.watch(workoutRepositoryProvider).watchWorkouts(userId),
    ref.watch(moodRepositoryProvider).watchMoodEntriesForDay(userId, now),
    ref.watch(goalsRepositoryProvider).watchGoals(userId),
    (meals, waterLogs, sleepLogs, workouts, moods, goals) {
      final caloriesConsumed = meals.fold<int>(0, (sum, m) => sum + m.calories);
      final waterGlasses =
          waterLogs.fold<int>(0, (sum, w) => sum + w.glasses);
      final sleepHours =
          sleepLogs.fold<double>(0.0, (sum, s) => sum + s.hours);
      final workoutDone =
          workouts.any((w) => AppDateUtils.isSameDay(w.performedAt, now));
      final moodLogged = moods.isNotEmpty;

      return scoreService.calculateBreakdown(
        DailyWellnessInput(
          caloriesConsumed: caloriesConsumed,
          calorieGoal: goals?.calorieGoal ?? 2000,
          waterGlasses: waterGlasses,
          waterGoal: goals?.waterGoal ?? 8,
          workoutDone: workoutDone,
          sleepHours: sleepHours,
          sleepGoal: goals?.sleepGoal ?? 8.0,
          moodLogged: moodLogged,
        ),
      );
    },
  );
});

/// Streams the user's current and best wellness streaks across the last 60 days.
final StreamProvider<StreakResult> streakProvider =
    StreamProvider<StreakResult>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) {
    return Stream<StreakResult>.value(
      const StreakResult(currentStreak: 0, bestStreak: 0),
    );
  }

  final now = DateTime.now();
  final today = AppDateUtils.startOfDay(now);
  final windowStart = today.subtract(const Duration(days: 59));
  final windowEnd = AppDateUtils.endOfDay(now);
  final scoreService = ref.watch(wellnessScoreServiceProvider);

  return _combineSix<
      List<Meal>,
      List<WaterLog>,
      List<SleepLog>,
      List<Workout>,
      List<MoodEntry>,
      UserGoal?,
      StreakResult>(
    ref.watch(mealsDaoProvider).watchMealsInRange(userId, windowStart, windowEnd),
    ref
        .watch(waterLogsDaoProvider)
        .watchWaterLogsInRange(userId, windowStart, windowEnd),
    ref
        .watch(sleepLogsDaoProvider)
        .watchSleepLogsInRange(userId, windowStart, windowEnd),
    ref.watch(workoutRepositoryProvider).watchWorkouts(userId),
    ref
        .watch(moodEntriesDaoProvider)
        .watchMoodEntriesInRange(userId, windowStart, windowEnd),
    ref.watch(goalsRepositoryProvider).watchGoals(userId),
    (meals, waterLogs, sleepLogs, workouts, moods, goals) {
      final calorieGoal = goals?.calorieGoal ?? 2000;
      final waterGoal = goals?.waterGoal ?? 8;
      final sleepGoal = goals?.sleepGoal ?? 8.0;

      final caloriesByDay = <DateTime, int>{};
      for (final meal in meals) {
        final day = AppDateUtils.startOfDay(meal.loggedAt);
        caloriesByDay[day] = (caloriesByDay[day] ?? 0) + meal.calories;
      }

      final waterByDay = <DateTime, int>{};
      for (final log in waterLogs) {
        final day = AppDateUtils.startOfDay(log.loggedAt);
        waterByDay[day] = (waterByDay[day] ?? 0) + log.glasses;
      }

      final sleepByDay = <DateTime, double>{};
      for (final log in sleepLogs) {
        final day = AppDateUtils.startOfDay(log.loggedAt);
        sleepByDay[day] = (sleepByDay[day] ?? 0.0) + log.hours;
      }

      final workoutDays = <DateTime>{};
      for (final w in workouts) {
        final day = AppDateUtils.startOfDay(w.performedAt);
        if (!day.isBefore(windowStart) && !day.isAfter(today)) {
          workoutDays.add(day);
        }
      }

      final moodDays = <DateTime>{};
      for (final m in moods) {
        moodDays.add(AppDateUtils.startOfDay(m.loggedAt));
      }

      final activeDays = <DateTime>{
        ...caloriesByDay.keys,
        ...waterByDay.keys,
        ...sleepByDay.keys,
        ...workoutDays,
        ...moodDays,
      };

      final dailyScores = activeDays.map((day) {
        final breakdown = scoreService.calculateBreakdown(
          DailyWellnessInput(
            caloriesConsumed: caloriesByDay[day] ?? 0,
            calorieGoal: calorieGoal,
            waterGlasses: waterByDay[day] ?? 0,
            waterGoal: waterGoal,
            workoutDone: workoutDays.contains(day),
            sleepHours: sleepByDay[day] ?? 0.0,
            sleepGoal: sleepGoal,
            moodLogged: moodDays.contains(day),
          ),
        );
        return DailyWellnessScore(date: day, score: breakdown.total);
      }).toList();

      return scoreService.calculateStreak(dailyScores, now: now);
    },
  );
});

/// Combines six reactive streams without requiring external Rx dependencies.
/// Streams the 14-day [WeeklySummary] comparing this week with last week.
final StreamProvider<WeeklySummary> weeklySummaryProvider =
    StreamProvider<WeeklySummary>((ref) {
  final userId = ref.watch(currentUserIdProvider);
  final insightService = ref.watch(insightServiceProvider);
  final now = DateTime.now();

  if (userId == null) {
    return Stream<WeeklySummary>.value(
      insightService.buildFromRaw(
        now: now,
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        moods: const [],
        goals: null,
      ),
    );
  }

  final today = AppDateUtils.startOfDay(now);
  final windowStart = today.subtract(const Duration(days: 13));
  final windowEnd = AppDateUtils.endOfDay(now);

  return _combineSix<
      List<Meal>,
      List<WaterLog>,
      List<SleepLog>,
      List<Workout>,
      List<MoodEntry>,
      UserGoal?,
      WeeklySummary>(
    ref.watch(mealsDaoProvider).watchMealsInRange(userId, windowStart, windowEnd),
    ref
        .watch(waterLogsDaoProvider)
        .watchWaterLogsInRange(userId, windowStart, windowEnd),
    ref
        .watch(sleepLogsDaoProvider)
        .watchSleepLogsInRange(userId, windowStart, windowEnd),
    ref.watch(workoutRepositoryProvider).watchWorkouts(userId),
    ref
        .watch(moodEntriesDaoProvider)
        .watchMoodEntriesInRange(userId, windowStart, windowEnd),
    ref.watch(goalsRepositoryProvider).watchGoals(userId),
    (meals, waterLogs, sleepLogs, workouts, moods, goals) {
      return insightService.buildFromRaw(
        now: now,
        meals: meals,
        waterLogs: waterLogs,
        sleepLogs: sleepLogs,
        workouts: workouts,
        moods: moods,
        goals: goals,
      );
    },
  );
});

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
