import '../entities/wellness_snapshot.dart';

/// Immutable daily inputs used to compute DailyVita's Wellness Score.
class DailyWellnessInput {
  const DailyWellnessInput({
    required this.caloriesConsumed,
    required this.calorieGoal,
    required this.waterGlasses,
    required this.waterGoal,
    required this.workoutDone,
    required this.sleepHours,
    required this.sleepGoal,
    required this.moodLogged,
  });

  final int caloriesConsumed;
  final int calorieGoal;
  final int waterGlasses;
  final int waterGoal;
  final bool workoutDone;
  final double sleepHours;
  final double sleepGoal;
  final bool moodLogged;
}

/// 0–100 breakdown across all 5 wellness pillars.
class WellnessBreakdown {
  const WellnessBreakdown({
    required this.total,
    required this.caloriesScore,
    required this.waterScore,
    required this.workoutScore,
    required this.sleepScore,
    required this.moodScore,
  });

  const WellnessBreakdown.empty()
      : total = 0,
        caloriesScore = 0,
        waterScore = 0,
        workoutScore = 0,
        sleepScore = 0,
        moodScore = 0;

  final int total;
  final int caloriesScore;
  final int waterScore;
  final int workoutScore;
  final int sleepScore;
  final int moodScore;
}

/// Score recorded for a specific calendar day.
class DailyWellnessScore {
  const DailyWellnessScore({
    required this.date,
    required this.score,
  });

  final DateTime date;
  final int score;
}

/// Current and all-time best streak summary.
class StreakResult {
  const StreakResult({
    required this.currentStreak,
    required this.bestStreak,
  });

  final int currentStreak;
  final int bestStreak;
}

/// Pure Dart service computing DailyVita's 0–100 Wellness Score and streaks.
///
/// Weights:
/// - Calories: 25% (100 within +/-10% of goal, linear decay outside, 0 if none)
/// - Water: 20% (min(glasses / goal, 1))
/// - Workout: 25% (100 if done today, else 0)
/// - Sleep: 15% (min(hours / goal, 1))
/// - Mood: 15% (100 if logged, else 0)
class WellnessScoreService {
  const WellnessScoreService();

  static const int streakThreshold = 60;

  WellnessBreakdown calculateBreakdown(DailyWellnessInput input) {
    final caloriesNorm = _calorieRatio(input.caloriesConsumed, input.calorieGoal);
    final waterNorm = _cappedRatio(
      input.waterGlasses.toDouble(),
      input.waterGoal.toDouble(),
    );
    final workoutNorm = input.workoutDone ? 1.0 : 0.0;
    final sleepNorm = _cappedRatio(input.sleepHours, input.sleepGoal);
    final moodNorm = input.moodLogged ? 1.0 : 0.0;

    final weighted = (caloriesNorm * 0.25) +
        (waterNorm * 0.20) +
        (workoutNorm * 0.25) +
        (sleepNorm * 0.15) +
        (moodNorm * 0.15);

    return WellnessBreakdown(
      total: (weighted * 100).round().clamp(0, 100),
      caloriesScore: (caloriesNorm * 100).round().clamp(0, 100),
      waterScore: (waterNorm * 100).round().clamp(0, 100),
      workoutScore: (workoutNorm * 100).round().clamp(0, 100),
      sleepScore: (sleepNorm * 100).round().clamp(0, 100),
      moodScore: (moodNorm * 100).round().clamp(0, 100),
    );
  }

  /// Convenience adapter for legacy [WellnessSnapshot] callers.
  int calculateScore(WellnessSnapshot snapshot) {
    return calculateBreakdown(
      DailyWellnessInput(
        caloriesConsumed: snapshot.caloriesConsumed,
        calorieGoal: snapshot.calorieGoal,
        waterGlasses: (snapshot.waterMl / 250).round(),
        waterGoal: (snapshot.waterGoalMl / 250).round(),
        workoutDone: snapshot.workoutMinutes > 0,
        sleepHours: snapshot.sleepHours,
        sleepGoal: snapshot.sleepGoalHours,
        moodLogged: snapshot.moodScore != null,
      ),
    ).total;
  }

  String labelForScore(int score) {
    final clamped = score.clamp(0, 100);
    if (clamped < 40) return 'Getting started';
    if (clamped < 60) return 'Keep going';
    if (clamped < 80) return 'Good';
    return 'Excellent';
  }

  /// Calculates [currentStreak] (consecutive days ending today or yesterday
  /// with score >= 60) and [bestStreak] across all recorded days.
  StreakResult calculateStreak(
    List<DailyWellnessScore> scores, {
    DateTime? now,
  }) {
    if (scores.isEmpty) {
      return const StreakResult(currentStreak: 0, bestStreak: 0);
    }

    final bestByDay = <DateTime, int>{};
    for (final entry in scores) {
      final day = _normalizeDay(entry.date);
      final existing = bestByDay[day];
      if (existing == null || entry.score > existing) {
        bestByDay[day] = entry.score;
      }
    }

    final qualifyingDays = bestByDay.entries
        .where((e) => e.value >= streakThreshold)
        .map((e) => e.key)
        .toList()
      ..sort();

    if (qualifyingDays.isEmpty) {
      return const StreakResult(currentStreak: 0, bestStreak: 0);
    }

    var bestStreak = 1;
    var run = 1;
    for (var i = 1; i < qualifyingDays.length; i++) {
      final diffDays = qualifyingDays[i].difference(qualifyingDays[i - 1]).inDays;
      if (diffDays == 1) {
        run += 1;
        if (run > bestStreak) bestStreak = run;
      } else {
        run = 1;
      }
    }

    final qualifyingSet = qualifyingDays.toSet();
    final today = _normalizeDay(now ?? DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));

    var cursor = qualifyingSet.contains(today)
        ? today
        : (qualifyingSet.contains(yesterday) ? yesterday : null);

    var currentStreak = 0;
    while (cursor != null && qualifyingSet.contains(cursor)) {
      currentStreak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return StreakResult(
      currentStreak: currentStreak,
      bestStreak: bestStreak,
    );
  }

  DateTime _normalizeDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  double _cappedRatio(double actual, double goal) {
    if (goal <= 0 || actual <= 0) return 0.0;
    return (actual / goal).clamp(0.0, 1.0);
  }

  /// Returns 1.0 when [consumed] is within +/-10% of [goal], scales linearly
  /// down to 0.0 outside that band, and returns 0.0 if nothing is logged.
  double _calorieRatio(int consumed, int goal) {
    if (goal <= 0 || consumed <= 0) return 0.0;
    final deviation = (consumed - goal).abs() / goal;
    if (deviation <= 0.10) return 1.0;
    return (1.0 - ((deviation - 0.10) / 0.90)).clamp(0.0, 1.0);
  }
}
