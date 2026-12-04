import '../data/local/app_database.dart';
import '../data/local/tables.dart';
import 'goal_calculator.dart';

/// Summary of planned meals for a single day compared against user goals.
class MealPlanDaySummary {
  const MealPlanDaySummary({
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.calorieGoal,
    required this.proteinGoalG,
    required this.carbsGoalG,
    required this.fatGoalG,
    this.goalHint,
  });

  final int totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final int calorieGoal;
  final int proteinGoalG;
  final int carbsGoalG;
  final int fatGoalG;
  final String? goalHint;

  double get progress => calorieGoal <= 0
      ? 0.0
      : (totalCalories / calorieGoal).clamp(0.0, 1.0);
}

/// Pure-Dart helper for meal planner totals, goal hints, and next planned meal lookup.
abstract final class MealPlannerCalculator {
  /// Computes planned day totals and a neutral hint when planned calories
  /// are outside 85%–115% of [calorieGoal].
  static MealPlanDaySummary summarizeDay({
    required List<PlannedMeal> meals,
    required UserGoal? goals,
  }) {
    final calorieGoal = goals?.calorieGoal ?? 2000;
    final defaultMacros = GoalCalculator.defaultMacrosForCalories(calorieGoal);

    var totalCalories = 0;
    var totalProteinG = 0.0;
    var totalCarbsG = 0.0;
    var totalFatG = 0.0;

    for (final meal in meals) {
      totalCalories += meal.calories;
      totalProteinG += meal.proteinG;
      totalCarbsG += meal.carbsG;
      totalFatG += meal.fatG;
    }

    String? hint;
    if (meals.isNotEmpty && calorieGoal > 0) {
      final ratio = totalCalories / calorieGoal;
      if (ratio < 0.85) {
        final diff = ((calorieGoal - totalCalories) / 10).round() * 10;
        if (diff > 0) {
          hint = 'About $diff kcal under your goal';
        }
      } else if (ratio > 1.15) {
        final diff = ((totalCalories - calorieGoal) / 10).round() * 10;
        if (diff > 0) {
          hint = 'About $diff kcal over your goal';
        }
      }
    }

    return MealPlanDaySummary(
      totalCalories: totalCalories,
      totalProteinG: totalProteinG,
      totalCarbsG: totalCarbsG,
      totalFatG: totalFatG,
      calorieGoal: calorieGoal,
      proteinGoalG: goals?.proteinGoalG ?? defaultMacros.proteinG,
      carbsGoalG: goals?.carbsGoalG ?? defaultMacros.carbsG,
      fatGoalG: goals?.fatGoalG ?? defaultMacros.fatG,
      goalHint: hint,
    );
  }

  /// Returns the next unlogged [PlannedMeal] ordered by [MealType] slot
  /// (breakfast -> lunch -> dinner -> snack) and then creation time.
  static PlannedMeal? nextUnloggedMeal(List<PlannedMeal> plannedMeals) {
    final unlogged = plannedMeals
        .where((m) => m.status == PlannedMealStatus.planned && !m.isDeleted)
        .toList();
    if (unlogged.isEmpty) return null;
    unlogged.sort((a, b) {
      final slotCmp = a.mealType.index.compareTo(b.mealType.index);
      if (slotCmp != 0) return slotCmp;
      return a.createdAt.compareTo(b.createdAt);
    });
    return unlogged.first;
  }
}
