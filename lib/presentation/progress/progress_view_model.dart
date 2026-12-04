import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/date_utils.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../domain/exercise_type.dart';
import '../../domain/goal_calculator.dart';
import '../../domain/services/badge_service.dart';
import '../../domain/services/wellness_score_service.dart';
import '../../providers/app_providers.dart';
import '../profile/profile_view_model.dart';

/// Time range filter for Progress charts and summary cards.
enum ProgressRange {
  week(7, 'Week'),
  month(30, 'Month');

  const ProgressRange(this.days, this.label);
  final int days;
  final String label;
}

/// Secondary chart metric toggle.
enum ProgressMetric {
  calories('Calories'),
  workoutMinutes('Workout minutes');

  const ProgressMetric(this.label);
  final String label;
}

/// Aggregated metrics for a single calendar day in the selected range.
class DailyProgressPoint {
  const DailyProgressPoint({
    required this.date,
    required this.wellnessScore,
    required this.calories,
    required this.workoutMinutes,
    required this.hasData,
  });

  final DateTime date;
  final int wellnessScore;
  final int calories;
  final int workoutMinutes;
  final bool hasData;
}

/// Personal-best heaviest lift across strength exercises.
class HeaviestLift {
  const HeaviestLift({
    required this.weightKg,
    required this.exerciseName,
    required this.date,
  });

  final double weightKg;
  final String exerciseName;
  final DateTime date;
}

/// Personal-best longest single distance exercise.
class LongestDistance {
  const LongestDistance({
    required this.distanceKm,
    required this.exerciseName,
    required this.date,
  });

  final double distanceKm;
  final String exerciseName;
  final DateTime date;
}

/// Personal-best fastest pace across distance exercises >= 1 km.
class FastestPace {
  const FastestPace({
    required this.distanceKm,
    required this.durationMin,
    required this.exerciseName,
    required this.date,
  });

  final double distanceKm;
  final double durationMin;
  final String exerciseName;
  final DateTime date;
}

/// Personal-best most reps in a single bodyweight set.
class MostBodyweightReps {
  const MostBodyweightReps({
    required this.reps,
    required this.exerciseName,
    required this.date,
  });

  final int reps;
  final String exerciseName;
  final DateTime date;
}

/// Immutable UI state for [ProgressScreen].
class ProgressState {
  const ProgressState({
    required this.range,
    required this.metric,
    required this.points,
    required this.averageScore,
    required this.bestStreak,
    required this.heaviestLift,
    this.longestDistance,
    this.fastestPace,
    this.mostBodyweightReps,
    this.totalDistanceKm = 0.0,
    required this.workoutsInPeriod,
    required this.calorieGoal,
    required this.badges,
    required this.newlyUnlockedBadges,
    required this.hasAnyData,
    this.weightEntries = const [],
    this.goalType,
  });

  final ProgressRange range;
  final ProgressMetric metric;
  final List<DailyProgressPoint> points;
  final int averageScore;
  final int bestStreak;
  final HeaviestLift? heaviestLift;
  final LongestDistance? longestDistance;
  final FastestPace? fastestPace;
  final MostBodyweightReps? mostBodyweightReps;
  final double totalDistanceKm;
  final int workoutsInPeriod;
  final int calorieGoal;
  final List<BadgeProgress> badges;
  final List<BadgeProgress> newlyUnlockedBadges;
  final bool hasAnyData;
  final List<BodyMetric> weightEntries;
  final GoalType? goalType;
}

class ProgressRangeNotifier extends Notifier<ProgressRange> {
  @override
  ProgressRange build() => ProgressRange.week;

  void setRange(ProgressRange range) => state = range;
}

final progressRangeProvider =
    NotifierProvider<ProgressRangeNotifier, ProgressRange>(
      ProgressRangeNotifier.new,
    );

class ProgressMetricNotifier extends Notifier<ProgressMetric> {
  @override
  ProgressMetric build() => ProgressMetric.calories;

  void setMetric(ProgressMetric metric) => state = metric;
}

final progressMetricProvider =
    NotifierProvider<ProgressMetricNotifier, ProgressMetric>(
      ProgressMetricNotifier.new,
    );

/// Pure mapper and aggregator for [ProgressScreen].
class ProgressViewModel {
  const ProgressViewModel._();

  static HeaviestLift? computeHeaviestLift(
    List<WorkoutExercise> exercises,
    List<Workout> workouts,
  ) {
    final workoutDates = <String, DateTime>{
      for (final w in workouts)
        if (!w.isDeleted) w.id: w.performedAt,
    };

    WorkoutExercise? best;
    for (final exercise in exercises) {
      if (exercise.isDeleted ||
          exercise.exerciseType != ExerciseType.strength) {
        continue;
      }
      final weight = exercise.weightKg;
      if (weight <= 0) continue;
      if (best == null || weight > best.weightKg) {
        best = exercise;
      }
    }

    if (best == null) return null;
    return HeaviestLift(
      weightKg: best.weightKg,
      exerciseName: best.name,
      date: workoutDates[best.workoutId] ?? best.updatedAt,
    );
  }

  static LongestDistance? computeLongestDistance(
    List<WorkoutExercise> exercises,
    List<Workout> workouts,
  ) {
    final workoutDates = <String, DateTime>{
      for (final w in workouts)
        if (!w.isDeleted) w.id: w.performedAt,
    };

    WorkoutExercise? best;
    for (final exercise in exercises) {
      if (exercise.isDeleted ||
          exercise.exerciseType != ExerciseType.distance) {
        continue;
      }
      final dist = exercise.distanceKm ?? 0.0;
      if (dist <= 0) continue;
      if (best == null || dist > (best.distanceKm ?? 0.0)) {
        best = exercise;
      }
    }

    if (best == null) return null;
    return LongestDistance(
      distanceKm: best.distanceKm!,
      exerciseName: best.name,
      date: workoutDates[best.workoutId] ?? best.updatedAt,
    );
  }

  static FastestPace? computeFastestPace(
    List<WorkoutExercise> exercises,
    List<Workout> workouts,
  ) {
    final workoutDates = <String, DateTime>{
      for (final w in workouts)
        if (!w.isDeleted) w.id: w.performedAt,
    };

    WorkoutExercise? best;
    double? bestPace;
    for (final exercise in exercises) {
      if (exercise.isDeleted ||
          exercise.exerciseType != ExerciseType.distance) {
        continue;
      }
      final dist = exercise.distanceKm ?? 0.0;
      final dur = exercise.durationMin ?? 0.0;
      if (dist < 1.0 || dur <= 0) continue;
      final pace = dur / dist;
      if (bestPace == null || pace < bestPace) {
        best = exercise;
        bestPace = pace;
      }
    }

    if (best == null) return null;
    return FastestPace(
      distanceKm: best.distanceKm!,
      durationMin: best.durationMin!,
      exerciseName: best.name,
      date: workoutDates[best.workoutId] ?? best.updatedAt,
    );
  }

  static MostBodyweightReps? computeMostBodyweightReps(
    List<WorkoutExercise> exercises,
    List<Workout> workouts,
  ) {
    final workoutDates = <String, DateTime>{
      for (final w in workouts)
        if (!w.isDeleted) w.id: w.performedAt,
    };

    WorkoutExercise? best;
    for (final exercise in exercises) {
      if (exercise.isDeleted ||
          exercise.exerciseType != ExerciseType.bodyweight) {
        continue;
      }
      if (exercise.reps <= 0) continue;
      if (best == null || exercise.reps > best.reps) {
        best = exercise;
      }
    }

    if (best == null) return null;
    return MostBodyweightReps(
      reps: best.reps,
      exerciseName: best.name,
      date: workoutDates[best.workoutId] ?? best.updatedAt,
    );
  }

  static ProgressState buildState({
    required ProgressRange range,
    required ProgressMetric metric,
    required List<Meal> meals,
    required List<WaterLog> waterLogs,
    required List<SleepLog> sleepLogs,
    required List<Workout> workouts,
    required List<WorkoutExercise> exercises,
    required List<MoodEntry> moods,
    required UserGoal? goals,
    List<BodyMetric> bodyMetrics = const [],
    required DateTime now,
    Map<String, DateTime> unlockedDates = const <String, DateTime>{},
    WellnessScoreService scoreService = const WellnessScoreService(),
    BadgeService badgeService = const BadgeService(),
  }) {
    final calorieGoal = goals?.calorieGoal ?? 2000;
    final waterGoal = goals?.waterGoal ?? 8;
    final sleepGoal = goals?.sleepGoal ?? 8.0;

    final activeMeals = meals.where((m) => !m.isDeleted).toList();
    final activeWater = waterLogs.where((w) => !w.isDeleted).toList();
    final activeSleep = sleepLogs.where((s) => !s.isDeleted).toList();
    final activeWorkouts = workouts.where((w) => !w.isDeleted).toList();
    final activeMoods = moods.where((m) => !m.isDeleted).toList();

    final hasAnyData =
        activeMeals.isNotEmpty ||
        activeWater.isNotEmpty ||
        activeSleep.isNotEmpty ||
        activeWorkouts.isNotEmpty ||
        activeMoods.isNotEmpty;

    final caloriesByDay = <DateTime, int>{};
    for (final meal in activeMeals) {
      final day = AppDateUtils.startOfDay(meal.loggedAt);
      caloriesByDay[day] = (caloriesByDay[day] ?? 0) + meal.calories;
    }

    final waterByDay = <DateTime, int>{};
    for (final log in activeWater) {
      final day = AppDateUtils.startOfDay(log.loggedAt);
      waterByDay[day] = (waterByDay[day] ?? 0) + log.glasses;
    }

    final sleepByDay = <DateTime, double>{};
    for (final log in activeSleep) {
      final day = AppDateUtils.startOfDay(log.loggedAt);
      sleepByDay[day] = (sleepByDay[day] ?? 0.0) + log.hours;
    }

    final workoutById = <String, Workout>{
      for (final w in activeWorkouts) w.id: w,
    };
    final exerciseDurByWorkout = <String, double>{};
    var timedTenMinCount = 0;
    for (final ex in exercises) {
      if (ex.isDeleted) continue;
      if ((ex.durationMin ?? 0) > 0) {
        exerciseDurByWorkout[ex.workoutId] =
            (exerciseDurByWorkout[ex.workoutId] ?? 0.0) + ex.durationMin!;
      }
      if (ex.exerciseType == ExerciseType.timed &&
          (ex.durationMin ?? 0) >= 10) {
        timedTenMinCount += 1;
      }
    }

    final workoutMinutesByDay = <DateTime, int>{};
    final workoutDays = <DateTime>{};
    for (final w in activeWorkouts) {
      final day = AppDateUtils.startOfDay(w.performedAt);
      workoutDays.add(day);
      final effectiveMin = w.durationMin > 0
          ? w.durationMin
          : (exerciseDurByWorkout[w.id]?.round() ?? 0);
      workoutMinutesByDay[day] = (workoutMinutesByDay[day] ?? 0) + effectiveMin;
      if ((w.type == WorkoutType.yogaAndMobility ||
              w.type == WorkoutType.recovery) &&
          effectiveMin >= 10) {
        timedTenMinCount += 1;
      }
    }

    final moodDays = <DateTime>{};
    for (final m in activeMoods) {
      moodDays.add(AppDateUtils.startOfDay(m.loggedAt));
    }

    // All-time daily scores for streak and maxScore badge.
    final allActiveDays = <DateTime>{
      ...caloriesByDay.keys,
      ...waterByDay.keys,
      ...sleepByDay.keys,
      ...workoutDays,
      ...moodDays,
    };

    var maxScore = 0;
    final allDailyScores = allActiveDays.map((day) {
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
      if (breakdown.total > maxScore) maxScore = breakdown.total;
      return DailyWellnessScore(date: day, score: breakdown.total);
    }).toList();

    final streakResult = scoreService.calculateStreak(allDailyScores, now: now);

    // Selected range points [today - (range.days - 1) .. today].
    final today = AppDateUtils.startOfDay(now);
    final rangeStart = today.subtract(Duration(days: range.days - 1));
    final rangeEnd = AppDateUtils.endOfDay(now);

    final points = <DailyProgressPoint>[];
    var scoreSum = 0;
    var scoredDays = 0;

    for (var i = 0; i < range.days; i++) {
      final day = rangeStart.add(Duration(days: i));
      final calories = caloriesByDay[day] ?? 0;
      final water = waterByDay[day] ?? 0;
      final sleep = sleepByDay[day] ?? 0.0;
      final workoutDone = workoutDays.contains(day);
      final workoutMinutes = workoutMinutesByDay[day] ?? 0;
      final moodLogged = moodDays.contains(day);
      final dayHasData =
          calories > 0 || water > 0 || sleep > 0 || workoutDone || moodLogged;

      final score = dayHasData
          ? scoreService
                .calculateBreakdown(
                  DailyWellnessInput(
                    caloriesConsumed: calories,
                    calorieGoal: calorieGoal,
                    waterGlasses: water,
                    waterGoal: waterGoal,
                    workoutDone: workoutDone,
                    sleepHours: sleep,
                    sleepGoal: sleepGoal,
                    moodLogged: moodLogged,
                  ),
                )
                .total
          : 0;

      if (dayHasData) {
        scoreSum += score;
        scoredDays += 1;
      }

      points.add(
        DailyProgressPoint(
          date: day,
          wellnessScore: score,
          calories: calories,
          workoutMinutes: workoutMinutes,
          hasData: dayHasData,
        ),
      );
    }

    final averageScore = scoredDays == 0 ? 0 : (scoreSum / scoredDays).round();
    final workoutsInPeriod = activeWorkouts
        .where(
          (w) =>
              !w.performedAt.isBefore(rangeStart) &&
              !w.performedAt.isAfter(rangeEnd),
        )
        .length;

    final waterGoalDays = waterByDay.values
        .where((glasses) => waterGoal > 0 && glasses >= waterGoal)
        .length;

    final longestDist = computeLongestDistance(exercises, activeWorkouts);
    final totalDistanceKm = exercises
        .where((e) {
          if (e.isDeleted || e.exerciseType != ExerciseType.distance) {
            return false;
          }
          final wDate = workoutById[e.workoutId]?.performedAt ?? e.updatedAt;
          return !wDate.isBefore(rangeStart) && !wDate.isAfter(rangeEnd);
        })
        .fold<double>(0.0, (sum, e) => sum + (e.distanceKm ?? 0.0));

    final badgeStats = BadgeStats(
      workoutCount: activeWorkouts.length,
      bestStreak: streakResult.bestStreak,
      waterGoalDays: waterGoalDays,
      moodEntryCount: activeMoods.length,
      mealLoggedDays: caloriesByDay.keys.length,
      maxScore: maxScore,
      maxDistanceKm: longestDist?.distanceKm ?? 0.0,
      timedTenMinCount: timedTenMinCount,
    );

    final badges = badgeService.evaluate(
      badgeStats,
      unlockedDates: unlockedDates,
    );
    final newlyUnlocked = badgeService.detectNewUnlocks(
      badges,
      unlockedDates.keys.toSet(),
    );

    final activeWeightEntries = bodyMetrics.where((b) {
      if (b.isDeleted) return false;
      final d = AppDateUtils.startOfDay(b.loggedAt);
      return !d.isBefore(rangeStart) && !d.isAfter(rangeEnd);
    }).toList()..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));

    return ProgressState(
      range: range,
      metric: metric,
      points: points,
      averageScore: averageScore,
      bestStreak: streakResult.bestStreak,
      heaviestLift: computeHeaviestLift(exercises, activeWorkouts),
      longestDistance: longestDist,
      fastestPace: computeFastestPace(exercises, activeWorkouts),
      mostBodyweightReps: computeMostBodyweightReps(exercises, activeWorkouts),
      totalDistanceKm: totalDistanceKm,
      workoutsInPeriod: workoutsInPeriod,
      calorieGoal: calorieGoal,
      badges: badges,
      newlyUnlockedBadges: newlyUnlocked,
      hasAnyData: hasAnyData || activeWeightEntries.isNotEmpty,
      weightEntries: activeWeightEntries,
      goalType: goals?.goalType,
    );
  }
}

/// Live reactive stream for [ProgressScreen], combining all 7 Drift streams.
final StreamProvider<ProgressState> progressStateProvider =
    StreamProvider<ProgressState>(retry: (_, _) => null, (ref) {
      final userId = ref.watch(currentUserIdProvider);
      final range = ref.watch(progressRangeProvider);
      final metric = ref.watch(progressMetricProvider);

      if (userId == null) {
        return Stream<ProgressState>.value(
          ProgressViewModel.buildState(
            range: range,
            metric: metric,
            meals: const [],
            waterLogs: const [],
            sleepLogs: const [],
            workouts: const [],
            exercises: const [],
            moods: const [],
            goals: null,
            now: DateTime.now(),
          ),
        );
      }

      final badgeRepo = ref.watch(badgeRepositoryProvider);
      final scoreService = ref.watch(wellnessScoreServiceProvider);
      final badgeService = ref.watch(badgeServiceProvider);
      final bodyMetrics =
          ref.watch(profileBodyMetricsProvider).value ?? const <BodyMetric>[];

      return _combineSeven<
        List<Meal>,
        List<WaterLog>,
        List<SleepLog>,
        List<Workout>,
        List<WorkoutExercise>,
        List<MoodEntry>,
        UserGoal?,
        ProgressState
      >(
        ref.watch(mealRepositoryProvider).watchMeals(userId),
        ref.watch(hydrationRepositoryProvider).watchWaterLogs(userId),
        ref.watch(sleepRepositoryProvider).watchSleepLogs(userId),
        ref.watch(workoutRepositoryProvider).watchWorkouts(userId),
        ref.watch(workoutRepositoryProvider).watchExercisesForUser(userId),
        ref.watch(moodRepositoryProvider).watchMoodEntries(userId),
        ref.watch(goalsRepositoryProvider).watchGoals(userId),
        (meals, water, sleep, workouts, exercises, moods, goals) {
          return ProgressViewModel.buildState(
            range: range,
            metric: metric,
            meals: meals,
            waterLogs: water,
            sleepLogs: sleep,
            workouts: workouts,
            exercises: exercises,
            moods: moods,
            goals: goals,
            bodyMetrics: bodyMetrics,
            now: DateTime.now(),
            unlockedDates: badgeRepo.getUnlockedBadges(userId),
            scoreService: scoreService,
            badgeService: badgeService,
          );
        },
      );
    });

/// Persists newly unlocked badges so celebratory dialogs appear only once.
class ProgressActions {
  const ProgressActions(this._ref);
  final Ref _ref;

  Future<void> markBadgesAnnounced(List<String> badgeIds) async {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null || badgeIds.isEmpty) return;
    await _ref
        .read(badgeRepositoryProvider)
        .markBadgesUnlocked(userId, badgeIds);
  }

  Future<void> syncNow() => _ref.read(syncServiceProvider).syncNow();
}

final progressActionsProvider = Provider<ProgressActions>(ProgressActions.new);

Stream<R> _combineSeven<A, B, C, D, E, F, G, R>(
  Stream<A> sa,
  Stream<B> sb,
  Stream<C> sc,
  Stream<D> sd,
  Stream<E> se,
  Stream<F> sf,
  Stream<G> sg,
  R Function(A a, B b, C c, D d, E e, F f, G g) combiner,
) {
  return Stream<R>.multi((controller) {
    A? a;
    B? b;
    C? c;
    D? d;
    E? e;
    F? f;
    G? g;
    var hasA = false;
    var hasB = false;
    var hasC = false;
    var hasD = false;
    var hasE = false;
    var hasF = false;
    var hasG = false;

    void emitIfReady() {
      if (hasA && hasB && hasC && hasD && hasE && hasF && hasG) {
        controller.add(
          combiner(a as A, b as B, c as C, d as D, e as E, f as F, g as G),
        );
      }
    }

    final subs = <StreamSubscription<dynamic>>[
      sa.listen((v) {
        a = v;
        hasA = true;
        emitIfReady();
      }, onError: controller.addError),
      sb.listen((v) {
        b = v;
        hasB = true;
        emitIfReady();
      }, onError: controller.addError),
      sc.listen((v) {
        c = v;
        hasC = true;
        emitIfReady();
      }, onError: controller.addError),
      sd.listen((v) {
        d = v;
        hasD = true;
        emitIfReady();
      }, onError: controller.addError),
      se.listen((v) {
        e = v;
        hasE = true;
        emitIfReady();
      }, onError: controller.addError),
      sf.listen((v) {
        f = v;
        hasF = true;
        emitIfReady();
      }, onError: controller.addError),
      sg.listen((v) {
        g = v;
        hasG = true;
        emitIfReady();
      }, onError: controller.addError),
    ];

    controller.onCancel = () async {
      for (final sub in subs) {
        await sub.cancel();
      }
    };
  });
}
