import 'package:intl/intl.dart';

import '../core/utils/date_utils.dart';
import '../data/local/app_database.dart';
import 'services/wellness_score_service.dart';

/// Aggregated single-day wellness metrics used by [InsightService].
class DailyInsightSnapshot {
  const DailyInsightSnapshot({
    required this.date,
    required this.wellnessScore,
    required this.calories,
    required this.waterGlasses,
    required this.sleepHours,
    required this.workoutsCount,
    required this.workoutMinutes,
    required this.moodAverage,
    required this.hasData,
    required this.breakdown,
  });

  final DateTime date;
  final int wellnessScore;
  final int calories;
  final int waterGlasses;
  final double sleepHours;
  final int workoutsCount;
  final int workoutMinutes;
  final double? moodAverage;
  final bool hasData;
  final WellnessBreakdown breakdown;
}

/// Aggregated 7-day metrics for either this week or last week.
class WeeklyPeriodStats {
  const WeeklyPeriodStats({
    required this.averageScore,
    required this.workouts,
    required this.totalWorkoutMinutes,
    required this.averageCalories,
    required this.averageWaterGlasses,
    required this.waterGoalHitDays,
    required this.averageSleepHours,
    required this.moodAverage,
    required this.daysWithData,
    required this.bestDayDate,
    required this.bestDayScore,
  });

  final int? averageScore;
  final int workouts;
  final int totalWorkoutMinutes;
  final int? averageCalories;
  final double? averageWaterGlasses;
  final int waterGoalHitDays;
  final double? averageSleepHours;
  final double? moodAverage;
  final int daysWithData;
  final DateTime? bestDayDate;
  final int? bestDayScore;
}

/// Complete 14-day comparison, rule-based insights, and next-step suggestion.
class WeeklySummary {
  const WeeklySummary({
    required this.thisWeek,
    required this.lastWeek,
    required this.scoreDelta,
    required this.dailyScoresThisWeek,
    required this.calorieGoal,
    required this.waterGoal,
    required this.sleepGoal,
    required this.insights,
    required this.suggestion,
  });

  final WeeklyPeriodStats thisWeek;
  final WeeklyPeriodStats lastWeek;
  final int? scoreDelta;
  final List<int> dailyScoresThisWeek;
  final int calorieGoal;
  final int waterGoal;
  final double sleepGoal;
  final List<String> insights;
  final String suggestion;

  bool get hasEnoughData => thisWeek.daysWithData >= 1;
}

/// Pure-Dart offline rule engine that produces weekly summaries, friendly
/// insights, and a next-step suggestion from the last 14 days of data.
class InsightService {
  const InsightService({
    this.scoreService = const WellnessScoreService(),
  });

  final WellnessScoreService scoreService;

  /// Builds a [WeeklySummary] from raw Drift rows over the last 14 days ending
  /// on [now] (days -6..0 = this week, days -13..-7 = last week).
  WeeklySummary buildFromRaw({
    required DateTime now,
    required List<Meal> meals,
    required List<WaterLog> waterLogs,
    required List<SleepLog> sleepLogs,
    required List<Workout> workouts,
    required List<MoodEntry> moods,
    required UserGoal? goals,
  }) {
    final today = AppDateUtils.startOfDay(now);
    final calorieGoal = goals?.calorieGoal ?? 2000;
    final waterGoal = goals?.waterGoal ?? 8;
    final sleepGoal = goals?.sleepGoal ?? 8.0;

    final caloriesByDay = <DateTime, int>{};
    for (final meal in meals) {
      if (meal.isDeleted) continue;
      final d = AppDateUtils.startOfDay(meal.loggedAt);
      caloriesByDay[d] = (caloriesByDay[d] ?? 0) + meal.calories;
    }

    final waterByDay = <DateTime, int>{};
    for (final log in waterLogs) {
      if (log.isDeleted) continue;
      final d = AppDateUtils.startOfDay(log.loggedAt);
      waterByDay[d] = (waterByDay[d] ?? 0) + log.glasses;
    }

    final sleepByDay = <DateTime, double>{};
    for (final log in sleepLogs) {
      if (log.isDeleted) continue;
      final d = AppDateUtils.startOfDay(log.loggedAt);
      sleepByDay[d] = (sleepByDay[d] ?? 0.0) + log.hours;
    }

    final workoutsCountByDay = <DateTime, int>{};
    final workoutMinByDay = <DateTime, int>{};
    for (final w in workouts) {
      if (w.isDeleted || w.isRoutine) continue;
      final d = AppDateUtils.startOfDay(w.performedAt);
      workoutsCountByDay[d] = (workoutsCountByDay[d] ?? 0) + 1;
      workoutMinByDay[d] = (workoutMinByDay[d] ?? 0) + w.durationMin;
    }

    final moodSumsByDay = <DateTime, List<int>>{};
    for (final m in moods) {
      if (m.isDeleted) continue;
      final d = AppDateUtils.startOfDay(m.loggedAt);
      moodSumsByDay.putIfAbsent(d, () => []).add(m.mood);
    }

    DailyInsightSnapshot buildDay(DateTime day) {
      final cal = caloriesByDay[day] ?? 0;
      final water = waterByDay[day] ?? 0;
      final sleep = sleepByDay[day] ?? 0.0;
      final wCount = workoutsCountByDay[day] ?? 0;
      final wMin = workoutMinByDay[day] ?? 0;
      final dayMoods = moodSumsByDay[day] ?? const <int>[];
      final moodAvg = dayMoods.isEmpty
          ? null
          : dayMoods.reduce((a, b) => a + b) / dayMoods.length;

      final hasData = cal > 0 ||
          water > 0 ||
          sleep > 0 ||
          wCount > 0 ||
          dayMoods.isNotEmpty;

      final breakdown = scoreService.calculateBreakdown(
        DailyWellnessInput(
          caloriesConsumed: cal,
          calorieGoal: calorieGoal,
          waterGlasses: water,
          waterGoal: waterGoal,
          workoutDone: wCount > 0,
          sleepHours: sleep,
          sleepGoal: sleepGoal,
          moodLogged: dayMoods.isNotEmpty,
        ),
      );

      return DailyInsightSnapshot(
        date: day,
        wellnessScore: breakdown.total,
        calories: cal,
        waterGlasses: water,
        sleepHours: sleep,
        workoutsCount: wCount,
        workoutMinutes: wMin,
        moodAverage: moodAvg,
        hasData: hasData,
        breakdown: breakdown,
      );
    }

    final lastWeekDays = List<DailyInsightSnapshot>.generate(
      7,
      (i) => buildDay(today.subtract(Duration(days: 13 - i))),
    );
    final thisWeekDays = List<DailyInsightSnapshot>.generate(
      7,
      (i) => buildDay(today.subtract(Duration(days: 6 - i))),
    );

    return buildSummary(
      thisWeekDays: thisWeekDays,
      lastWeekDays: lastWeekDays,
      calorieGoal: calorieGoal,
      waterGoal: waterGoal,
      sleepGoal: sleepGoal,
    );
  }

  /// Pure computation from pre-aggregated 7-day snapshot lists.
  WeeklySummary buildSummary({
    required List<DailyInsightSnapshot> thisWeekDays,
    required List<DailyInsightSnapshot> lastWeekDays,
    int calorieGoal = 2000,
    int waterGoal = 8,
    double sleepGoal = 8.0,
  }) {
    final thisWeek = _summarizePeriod(thisWeekDays, waterGoal: waterGoal);
    final lastWeek = _summarizePeriod(lastWeekDays, waterGoal: waterGoal);

    final int? scoreDelta =
        (thisWeek.averageScore != null && lastWeek.averageScore != null)
            ? (thisWeek.averageScore! - lastWeek.averageScore!)
            : null;

    final insights = _buildInsights(
      thisWeek: thisWeek,
      lastWeek: lastWeek,
      calorieGoal: calorieGoal,
      sleepGoal: sleepGoal,
    );

    final suggestion = _pickSuggestion(thisWeekDays);

    return WeeklySummary(
      thisWeek: thisWeek,
      lastWeek: lastWeek,
      scoreDelta: scoreDelta,
      dailyScoresThisWeek: thisWeekDays.map((d) => d.wellnessScore).toList(),
      calorieGoal: calorieGoal,
      waterGoal: waterGoal,
      sleepGoal: sleepGoal,
      insights: insights,
      suggestion: suggestion,
    );
  }

  WeeklyPeriodStats _summarizePeriod(
    List<DailyInsightSnapshot> days, {
    required int waterGoal,
  }) {
    final activeDays = days.where((d) => d.hasData).toList();
    if (activeDays.isEmpty) {
      return const WeeklyPeriodStats(
        averageScore: null,
        workouts: 0,
        totalWorkoutMinutes: 0,
        averageCalories: null,
        averageWaterGlasses: null,
        waterGoalHitDays: 0,
        averageSleepHours: null,
        moodAverage: null,
        daysWithData: 0,
        bestDayDate: null,
        bestDayScore: null,
      );
    }

    final avgScore = (activeDays
                .map((d) => d.wellnessScore)
                .reduce((a, b) => a + b) /
            activeDays.length)
        .round();

    var workouts = 0;
    var workoutMin = 0;
    var waterHitDays = 0;

    final calorieDays = <int>[];
    final waterDays = <int>[];
    final sleepDays = <double>[];
    final moodDays = <double>[];

    DailyInsightSnapshot? bestDay;
    for (final d in activeDays) {
      workouts += d.workoutsCount;
      workoutMin += d.workoutMinutes;
      if (d.waterGlasses >= waterGoal && waterGoal > 0) {
        waterHitDays++;
      }
      if (d.calories > 0) calorieDays.add(d.calories);
      if (d.waterGlasses > 0) waterDays.add(d.waterGlasses);
      if (d.sleepHours > 0) sleepDays.add(d.sleepHours);
      if (d.moodAverage != null) moodDays.add(d.moodAverage!);
      if (bestDay == null || d.wellnessScore > bestDay.wellnessScore) {
        bestDay = d;
      }
    }

    return WeeklyPeriodStats(
      averageScore: avgScore,
      workouts: workouts,
      totalWorkoutMinutes: workoutMin,
      averageCalories: calorieDays.isEmpty
          ? null
          : (calorieDays.reduce((a, b) => a + b) / calorieDays.length).round(),
      averageWaterGlasses: waterDays.isEmpty
          ? null
          : waterDays.reduce((a, b) => a + b) / waterDays.length,
      waterGoalHitDays: waterHitDays,
      averageSleepHours: sleepDays.isEmpty
          ? null
          : sleepDays.reduce((a, b) => a + b) / sleepDays.length,
      moodAverage: moodDays.isEmpty
          ? null
          : moodDays.reduce((a, b) => a + b) / moodDays.length,
      daysWithData: activeDays.length,
      bestDayDate: bestDay?.date,
      bestDayScore: bestDay?.wellnessScore,
    );
  }

  List<String> _buildInsights({
    required WeeklyPeriodStats thisWeek,
    required WeeklyPeriodStats lastWeek,
    required int calorieGoal,
    required double sleepGoal,
  }) {
    if (thisWeek.daysWithData == 0) return const [];

    final messages = <String>[];

    // 1. Water goal insight
    if (thisWeek.waterGoalHitDays > 0) {
      if (lastWeek.daysWithData > 0 &&
          thisWeek.waterGoalHitDays > lastWeek.waterGoalHitDays) {
        messages.add(
          'You hit your water goal ${thisWeek.waterGoalHitDays} of 7 days, '
          'up from ${lastWeek.waterGoalHitDays}',
        );
      } else if (thisWeek.waterGoalHitDays >= 3) {
        messages.add(
          'You hit your water goal ${thisWeek.waterGoalHitDays} of 7 days this week',
        );
      }
    }

    // 2. Best day insight
    if (thisWeek.bestDayDate != null && (thisWeek.bestDayScore ?? 0) > 0) {
      final dayName = DateFormat('EEEE').format(thisWeek.bestDayDate!);
      messages.add(
        'Your best day was $dayName (score ${thisWeek.bestDayScore})',
      );
    }

    // 3. Workout comparison / total insight
    if (lastWeek.daysWithData > 0 && thisWeek.workouts > lastWeek.workouts) {
      final diff = thisWeek.workouts - lastWeek.workouts;
      final diffLabel = diff == 1 ? 'one' : '$diff';
      final timesLabel = thisWeek.workouts == 1 ? 'time' : 'times';
      messages.add(
        'You trained ${thisWeek.workouts} $timesLabel this week, '
        '$diffLabel more than last week',
      );
    } else if (thisWeek.workouts > 0) {
      final timesLabel = thisWeek.workouts == 1 ? 'workout' : 'workouts';
      messages.add(
        'You completed ${thisWeek.workouts} $timesLabel '
        '(${thisWeek.totalWorkoutMinutes} min) this week',
      );
    }

    // 4. Sleep average insight
    if (thisWeek.averageSleepHours != null && sleepGoal > 0) {
      final avg = thisWeek.averageSleepHours!;
      if (avg >= sleepGoal) {
        messages.add(
          'Sleep averaged ${formatHoursMinutes(avg)}, meeting your goal',
        );
      } else if (sleepGoal - avg >= 0.5) {
        messages.add(
          'Sleep averaged ${formatHoursMinutes(avg)}, '
          'about ${formatHoursMinutes(sleepGoal - avg)} under your goal',
        );
      }
    }

    // 5. Calories on target insight
    if (thisWeek.averageCalories != null && calorieGoal > 0) {
      final ratio = thisWeek.averageCalories! / calorieGoal;
      if (ratio >= 0.9 && ratio <= 1.1) {
        messages.add(
          'Calories averaged ${thisWeek.averageCalories} kcal, right around your goal',
        );
      }
    }

    // 6. Mood insight
    if (thisWeek.moodAverage != null && thisWeek.moodAverage! >= 3.5) {
      messages.add(
        'Mood averaged ${thisWeek.moodAverage!.toStringAsFixed(1)} / 5 this week',
      );
    }

    return messages.take(3).toList(growable: false);
  }

  /// Picks one gentle next-step suggestion from a rule table based on the
  /// weakest Wellness Score pillar across logged days this week.
  String _pickSuggestion(List<DailyInsightSnapshot> thisWeekDays) {
    final active = thisWeekDays.where((d) => d.hasData).toList();
    if (active.isEmpty) {
      return 'Log your first meal, glass of water, or workout to get started';
    }

    final n = active.length;
    final avgScores = <String, double>{
      'workout':
          active.map((d) => d.breakdown.workoutScore).reduce((a, b) => a + b) /
              n,
      'water':
          active.map((d) => d.breakdown.waterScore).reduce((a, b) => a + b) / n,
      'sleep':
          active.map((d) => d.breakdown.sleepScore).reduce((a, b) => a + b) / n,
      'calories':
          active.map((d) => d.breakdown.caloriesScore).reduce((a, b) => a + b) /
              n,
      'mood':
          active.map((d) => d.breakdown.moodScore).reduce((a, b) => a + b) / n,
    };

    String weakest = 'workout';
    var lowest = double.infinity;
    avgScores.forEach((key, value) {
      if (value < lowest) {
        lowest = value;
        weakest = key;
      }
    });

    return switch (weakest) {
      'workout' => 'Try a 10-minute evening walk tonight',
      'water' => 'Keep a water bottle nearby for one extra glass today',
      'sleep' => 'Start a 15-minute wind-down before bed tonight',
      'calories' => "Plan tomorrow's breakfast tonight to stay steady",
      'mood' => 'Take 30 seconds for a quick mood check-in today',
      _ => 'Keep up your steady daily rhythm',
    };
  }

  static String formatHoursMinutes(double hours) {
    final totalMin = (hours * 60).round().clamp(0, 24 * 60);
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (m == 0) return '${h}h';
    if (h == 0) return '${m}m';
    return '${h}h ${m}m';
  }
}
