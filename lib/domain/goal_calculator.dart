/// Biological sex options used for BMR estimation.
enum UserSex {
  male('Male'),
  female('Female'),
  other('Other');

  const UserSex(this.label);
  final String label;
}

/// Daily physical activity levels with standard TDEE multipliers.
enum ActivityLevel {
  sedentary('Sedentary', 'Little or no exercise', 1.2),
  light('Light', 'Light exercise 1–3 days/week', 1.375),
  moderate('Moderate', 'Moderate exercise 3–5 days/week', 1.55),
  active('Active', 'Hard exercise 6–7 days/week', 1.725);

  const ActivityLevel(this.label, this.subtitle, this.factor);
  final String label;
  final String subtitle;
  final double factor;
}

/// Primary body/fitness goal direction.
enum GoalType {
  lose('Lose weight', 'Gradual deficit (-500 kcal)', 'Goal: Lose weight'),
  maintain('Maintain', 'Stay steady at maintenance', 'Goal: Maintain weight'),
  gain('Gain weight', 'Lean surplus (+300 kcal)', 'Goal: Gain weight');

  const GoalType(this.label, this.subtitle, this.chartHint);
  final String label;
  final String subtitle;
  final String chartHint;
}

/// Result of [GoalCalculator.calculate].
class CalculatedGoals {
  const CalculatedGoals({
    required this.bmr,
    required this.tdee,
    required this.calorieGoal,
    required this.proteinGoalG,
    required this.carbsGoalG,
    required this.fatGoalG,
    required this.waterGoal,
    required this.sleepGoal,
    required this.bmi,
    required this.bmiCategory,
  });

  final double bmr;
  final double tdee;
  final int calorieGoal;
  final int proteinGoalG;
  final int carbsGoalG;
  final int fatGoalG;
  final int waterGoal;
  final double sleepGoal;
  final double bmi;
  final String bmiCategory;
}

/// Pure-Dart calculator for BMR, TDEE, daily calorie/macro/water/sleep goals, and BMI.
///
/// Estimates only, not medical advice.
abstract final class GoalCalculator {
  static const int minAge = 13;
  static const int maxAge = 100;
  static const double minHeightCm = 100.0;
  static const double maxHeightCm = 250.0;
  static const double minWeightKg = 30.0;
  static const double maxWeightKg = 300.0;
  static const int minCalorieGoal = 1200;
  static const int maxCalorieGoal = 4500;
  static const int minWaterGlasses = 6;
  static const int maxWaterGlasses = 14;
  static const double defaultSleepHours = 8.0;

  static int ageFromBirthYear(int birthYear, {int? currentYear}) {
    final year = currentYear ?? DateTime.now().year;
    return (year - birthYear).clamp(minAge, maxAge);
  }

  /// Mifflin-St Jeor BMR equation.
  static double computeBmr({
    required UserSex sex,
    required double weightKg,
    required double heightCm,
    required int age,
  }) {
    final safeWeight =
        weightKg.isFinite ? weightKg.clamp(minWeightKg, maxWeightKg) : 70.0;
    final safeHeight =
        heightCm.isFinite ? heightCm.clamp(minHeightCm, maxHeightCm) : 170.0;
    final safeAge = age.clamp(minAge, maxAge);

    final base = 10.0 * safeWeight + 6.25 * safeHeight - 5.0 * safeAge;
    return switch (sex) {
      UserSex.male => base + 5.0,
      UserSex.female => base - 161.0,
      UserSex.other => ((base + 5.0) + (base - 161.0)) / 2.0,
    };
  }

  static double computeTdee(double bmr, ActivityLevel activityLevel) {
    if (!bmr.isFinite || bmr <= 0) return 2000.0;
    return bmr * activityLevel.factor;
  }

  static int computeCalorieGoal(double tdee, GoalType goalType) {
    final safeTdee = tdee.isFinite && tdee > 0 ? tdee : 2000.0;
    final adjusted = switch (goalType) {
      GoalType.lose => safeTdee - 500.0,
      GoalType.maintain => safeTdee,
      GoalType.gain => safeTdee + 300.0,
    };
    final rounded = (adjusted / 10.0).round() * 10;
    return rounded.clamp(minCalorieGoal, maxCalorieGoal);
  }

  static ({int proteinG, int carbsG, int fatG}) computeMacros({
    required int calorieGoal,
    required double weightKg,
    required GoalType goalType,
  }) {
    final safeCalories = calorieGoal.clamp(minCalorieGoal, maxCalorieGoal);
    final safeWeight =
        weightKg.isFinite ? weightKg.clamp(minWeightKg, maxWeightKg) : 70.0;

    final proteinPerKg = goalType == GoalType.maintain ? 1.6 : 1.8;
    final proteinG = (safeWeight * proteinPerKg).round().clamp(0, 500);
    final fatG = ((safeCalories * 0.25) / 9.0).round().clamp(0, 300);
    final remainingKcal = safeCalories - (proteinG * 4) - (fatG * 9);
    final carbsG = (remainingKcal / 4.0).round().clamp(0, 1000);

    return (proteinG: proteinG, carbsG: carbsG, fatG: fatG);
  }

  /// Derives default macro targets from [calorieGoal] when explicit macro goals are absent.
  static ({int proteinG, int carbsG, int fatG}) defaultMacrosForCalories(
    int calorieGoal,
  ) {
    final safeCalories = calorieGoal <= 0 ? 2000 : calorieGoal;
    final proteinG = ((safeCalories * 0.25) / 4.0).round().clamp(0, 500);
    final fatG = ((safeCalories * 0.25) / 9.0).round().clamp(0, 300);
    final carbsG = ((safeCalories - (proteinG * 4) - (fatG * 9)) / 4.0)
        .round()
        .clamp(0, 1000);
    return (proteinG: proteinG, carbsG: carbsG, fatG: fatG);
  }

  static int computeWaterGoal(double weightKg) {
    final safeWeight =
        weightKg.isFinite ? weightKg.clamp(minWeightKg, maxWeightKg) : 70.0;
    final glasses = ((safeWeight * 35.0) / 250.0).round();
    return glasses.clamp(minWaterGlasses, maxWaterGlasses);
  }

  static ({double bmi, String category}) computeBmi({
    required double weightKg,
    required double heightCm,
  }) {
    if (!weightKg.isFinite ||
        !heightCm.isFinite ||
        weightKg <= 0 ||
        heightCm <= 0) {
      return (bmi: 0.0, category: 'Unknown');
    }
    final heightM = heightCm / 100.0;
    if (heightM <= 0) return (bmi: 0.0, category: 'Unknown');
    final raw = weightKg / (heightM * heightM);
    final rounded = (raw * 10.0).round() / 10.0;
    final category = bmiCategoryFor(rounded);
    return (bmi: rounded, category: category);
  }

  static String bmiCategoryFor(double bmi) {
    if (!bmi.isFinite || bmi <= 0) return 'Unknown';
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25.0) return 'Normal';
    if (bmi < 30.0) return 'Overweight';
    return 'Obese';
  }

  static CalculatedGoals calculate({
    required UserSex sex,
    required int birthYear,
    required double heightCm,
    required double weightKg,
    required ActivityLevel activityLevel,
    required GoalType goalType,
    int? currentYear,
  }) {
    final age = ageFromBirthYear(birthYear, currentYear: currentYear);
    final bmr = computeBmr(
      sex: sex,
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
    );
    final tdee = computeTdee(bmr, activityLevel);
    final calorieGoal = computeCalorieGoal(tdee, goalType);
    final macros = computeMacros(
      calorieGoal: calorieGoal,
      weightKg: weightKg,
      goalType: goalType,
    );
    final waterGoal = computeWaterGoal(weightKg);
    final bmiResult = computeBmi(weightKg: weightKg, heightCm: heightCm);

    return CalculatedGoals(
      bmr: bmr,
      tdee: tdee,
      calorieGoal: calorieGoal,
      proteinGoalG: macros.proteinG,
      carbsGoalG: macros.carbsG,
      fatGoalG: macros.fatG,
      waterGoal: waterGoal,
      sleepGoal: defaultSleepHours,
      bmi: bmiResult.bmi,
      bmiCategory: bmiResult.category,
    );
  }
}
