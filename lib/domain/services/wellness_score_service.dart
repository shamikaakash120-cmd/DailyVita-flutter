import '../entities/wellness_snapshot.dart';

/// Computes DailyVita's 0–100 Wellness Score from daily health pillars.
///
/// Weights:
/// - Movement (workouts): 30%
/// - Hydration: 25%
/// - Sleep: 25%
/// - Nutrition balance: 10%
/// - Mood check-in: 10%
class WellnessScoreService {
  const WellnessScoreService();

  int calculateScore(WellnessSnapshot snapshot) {
    final movement = _ratio(
      snapshot.workoutMinutes.toDouble(),
      snapshot.workoutGoalMinutes.toDouble(),
    );
    final hydration = _ratio(
      snapshot.waterMl.toDouble(),
      snapshot.waterGoalMl.toDouble(),
    );
    final sleep = _ratio(snapshot.sleepHours, snapshot.sleepGoalHours);
    final nutrition = _calorieBalanceScore(
      snapshot.caloriesConsumed,
      snapshot.calorieGoal,
    );
    final mood = snapshot.moodScore == null
        ? 0.5
        : (snapshot.moodScore!.clamp(1, 5) / 5.0);

    final weighted = (movement * 0.30) +
        (hydration * 0.25) +
        (sleep * 0.25) +
        (nutrition * 0.10) +
        (mood * 0.10);

    return (weighted * 100).round().clamp(0, 100);
  }

  double _ratio(double actual, double goal) {
    if (goal <= 0) return 0.0;
    return (actual / goal).clamp(0.0, 1.0);
  }

  /// Rewards staying close to the calorie target; penalizes extreme deficits
  /// or surpluses symmetrically.
  double _calorieBalanceScore(int consumed, int goal) {
    if (goal <= 0 || consumed <= 0) return 0.0;
    final deviation = (consumed - goal).abs() / goal;
    return (1.0 - deviation).clamp(0.0, 1.0);
  }
}
