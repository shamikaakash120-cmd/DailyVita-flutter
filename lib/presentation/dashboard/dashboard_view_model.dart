import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../data/local/app_database.dart';
import '../../domain/entities/mood_level.dart';
import '../../domain/meal_planner_calculator.dart';
import '../../domain/services/wellness_score_service.dart';
import '../../domain/weekly_plan_resolver.dart';
import '../../providers/app_providers.dart';
import '../workouts/weekly_plan_screen.dart';

/// Immutable UI state for the Dashboard screen.
class DashboardState {
  const DashboardState({
    required this.greeting,
    required this.breakdown,
    required this.scoreLabel,
    required this.currentStreak,
    required this.bestStreak,
    required this.caloriesConsumed,
    required this.calorieGoal,
    required this.waterGlasses,
    required this.waterGoal,
    required this.sleepHours,
    required this.sleepGoal,
    required this.moodScore,
    required this.todayWorkout,
    required this.latestWorkout,
    this.todayPlan,
    this.nextPlannedMeal,
    required this.hasAnyData,
  });

  final String greeting;
  final WellnessBreakdown breakdown;
  final String scoreLabel;
  final int currentStreak;
  final int bestStreak;
  final int caloriesConsumed;
  final int calorieGoal;
  final int waterGlasses;
  final int waterGoal;
  final double? sleepHours;
  final double sleepGoal;
  final int? moodScore;
  final Workout? todayWorkout;
  final Workout? latestWorkout;
  final TodayPlanResolution? todayPlan;
  final PlannedMeal? nextPlannedMeal;
  final bool hasAnyData;

  bool get allDailyGoalsMet =>
      breakdown.caloriesScore >= 90 &&
      breakdown.waterScore >= 100 &&
      breakdown.workoutScore >= 100 &&
      breakdown.sleepScore >= 100 &&
      breakdown.moodScore >= 100;
}

/// Pure mapper & coordinator for [DashboardScreen].
class DashboardViewModel {
  const DashboardViewModel._();

  static String buildGreeting(String? displayName, DateTime now) {
    final hour = now.hour;
    final prefix = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');

    final trimmed = displayName?.trim() ?? '';
    if (trimmed.isEmpty) return prefix;
    final firstName = trimmed.split(RegExp(r'\s+')).first;
    return '$prefix, $firstName';
  }

  static String formatSleepDuration(double? hours) {
    if (hours == null || hours <= 0) return 'Not logged';
    final totalMinutes = (hours * 60).round();
    final h = totalMinutes ~/ 60;
    final m = totalMinutes % 60;
    if (m == 0) return '${h}h 0m';
    return '${h}h ${m}m';
  }

  static String formatMoodLabel(int? score) => MoodLevel.labelFor(score);

  static DashboardState buildState({
    required List<Meal> meals,
    required List<WaterLog> waterLogs,
    required List<SleepLog> sleepLogs,
    required List<MoodEntry> moods,
    required List<Workout> workouts,
    required UserGoal? goals,
    required WellnessBreakdown breakdown,
    required StreakResult streak,
    required String? displayName,
    required DateTime now,
    TodayPlanResolution? todayPlan,
    PlannedMeal? nextPlannedMeal,
    WellnessScoreService scoreService = const WellnessScoreService(),
  }) {
    final caloriesConsumed = meals.fold<int>(0, (sum, m) => sum + m.calories);
    final waterGlasses = waterLogs.fold<int>(0, (sum, w) => sum + w.glasses);
    final totalSleep = sleepLogs.fold<double>(0.0, (sum, s) => sum + s.hours);
    final sleepHours = sleepLogs.isEmpty ? null : totalSleep;
    final moodScore = moods.isEmpty ? null : moods.first.mood;

    Workout? todayWorkout;
    for (final w in workouts) {
      if (AppDateUtils.isSameDay(w.performedAt, now)) {
        todayWorkout = w;
        break;
      }
    }
    final latestWorkout =
        todayWorkout ?? (workouts.isNotEmpty ? workouts.first : null);

    final hasAnyData = meals.isNotEmpty ||
        waterLogs.isNotEmpty ||
        sleepLogs.isNotEmpty ||
        moods.isNotEmpty ||
        workouts.isNotEmpty ||
        todayPlan?.kind == TodayPlanKind.plannedRoutine ||
        todayPlan?.kind == TodayPlanKind.restDay;

    return DashboardState(
      greeting: buildGreeting(displayName, now),
      breakdown: breakdown,
      scoreLabel: scoreService.labelForScore(breakdown.total),
      currentStreak: streak.currentStreak,
      bestStreak: streak.bestStreak,
      caloriesConsumed: caloriesConsumed,
      calorieGoal: goals?.calorieGoal ?? 2000,
      waterGlasses: waterGlasses,
      waterGoal: goals?.waterGoal ?? 8,
      sleepHours: sleepHours,
      sleepGoal: goals?.sleepGoal ?? 8.0,
      moodScore: moodScore,
      todayWorkout: todayWorkout,
      latestWorkout: latestWorkout,
      todayPlan: todayPlan,
      nextPlannedMeal: nextPlannedMeal,
      hasAnyData: hasAnyData,
    );
  }
}

final StreamProvider<DashboardState> dashboardStateProvider =
    StreamProvider<DashboardState>(
  retry: (_, _) => null,
  (ref) {
  final user = ref.watch(authStateProvider).value;
  final userId = ref.watch(currentUserIdProvider) ?? user?.uid;
  final now = DateTime.now();
  final scoreService = ref.watch(wellnessScoreServiceProvider);
  final plans =
      ref.watch(weeklyPlanStreamProvider).value ?? const <WeeklyPlan>[];
  final routines =
      ref.watch(routinesStreamProvider).value ?? const <Workout>[];
  final todayPlanned =
      ref.watch(todayPlannedMealsStreamProvider).value ?? const <PlannedMeal>[];
  final nextPlannedMeal = MealPlannerCalculator.nextUnloggedMeal(todayPlanned);

  if (userId == null) {
    return Stream<DashboardState>.value(
      DashboardViewModel.buildState(
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        moods: const [],
        workouts: const [],
        goals: null,
        breakdown: const WellnessBreakdown.empty(),
        streak: const StreakResult(currentStreak: 0, bestStreak: 0),
        displayName: null,
        now: now,
        scoreService: scoreService,
      ),
    );
  }

  return _combineSix<
      List<Meal>,
      List<WaterLog>,
      List<SleepLog>,
      List<MoodEntry>,
      List<Workout>,
      UserGoal?,
      DashboardState>(
    ref.watch(mealRepositoryProvider).watchMealsForDay(userId, now),
    ref.watch(hydrationRepositoryProvider).watchWaterLogsForDay(userId, now),
    ref.watch(sleepRepositoryProvider).watchSleepLogsForDay(userId, now),
    ref.watch(moodRepositoryProvider).watchMoodEntriesForDay(userId, now),
    ref.watch(workoutRepositoryProvider).watchWorkouts(userId),
    ref.watch(goalsRepositoryProvider).watchGoals(userId),
    (meals, waterLogs, sleepLogs, moods, workouts, goals) {
      final caloriesConsumed = meals.fold<int>(0, (sum, m) => sum + m.calories);
      final waterGlasses =
          waterLogs.fold<int>(0, (sum, w) => sum + w.glasses);
      final sleepHours =
          sleepLogs.fold<double>(0.0, (sum, s) => sum + s.hours);
      final workoutDone =
          workouts.any((w) => AppDateUtils.isSameDay(w.performedAt, now));
      final breakdown = scoreService.calculateBreakdown(
        DailyWellnessInput(
          caloriesConsumed: caloriesConsumed,
          calorieGoal: goals?.calorieGoal ?? 2000,
          waterGlasses: waterGlasses,
          waterGoal: goals?.waterGoal ?? 8,
          workoutDone: workoutDone,
          sleepHours: sleepHours,
          sleepGoal: goals?.sleepGoal ?? 8.0,
          moodLogged: moods.isNotEmpty,
        ),
      );

      return DashboardViewModel.buildState(
        meals: meals,
        waterLogs: waterLogs,
        sleepLogs: sleepLogs,
        moods: moods,
        workouts: workouts,
        goals: goals,
        breakdown: breakdown,
        streak: const StreakResult(currentStreak: 0, bestStreak: 0),
        displayName: user?.displayName ?? user?.email,
        now: now,
        todayPlan: WeeklyPlanResolver.resolveForDate(
          now: now,
          plans: plans,
          routines: routines,
          loggedWorkouts: workouts,
        ),
        nextPlannedMeal: nextPlannedMeal,
        scoreService: scoreService,
      );
    },
  );
  },
);

/// Encapsulates user-initiated mutations from the Dashboard.
class DashboardActions {
  const DashboardActions(this._ref);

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

  Future<Result<void>> undoWaterLog(String logId) {
    return _ref.read(hydrationRepositoryProvider).deleteWaterLog(logId);
  }

  Future<void> syncNow() async {
    if (_ref.read(currentUserIdProvider) == null) return;
    await _ref.read(syncServiceProvider).syncNow();
  }
}

final Provider<DashboardActions> dashboardActionsProvider =
    Provider<DashboardActions>((ref) => DashboardActions(ref));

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
