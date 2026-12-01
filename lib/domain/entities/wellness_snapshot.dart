/// Daily health inputs aggregated for the Dashboard's Wellness Score.
class WellnessSnapshot {
  const WellnessSnapshot({
    required this.workoutMinutes,
    required this.workoutGoalMinutes,
    required this.waterMl,
    required this.waterGoalMl,
    required this.sleepHours,
    required this.sleepGoalHours,
    required this.caloriesConsumed,
    required this.calorieGoal,
    this.moodScore,
  });

  final int workoutMinutes;
  final int workoutGoalMinutes;
  final int waterMl;
  final int waterGoalMl;
  final double sleepHours;
  final double sleepGoalHours;
  final int caloriesConsumed;
  final int calorieGoal;

  /// Optional 1..5 mood rating logged for the day.
  final int? moodScore;
}
