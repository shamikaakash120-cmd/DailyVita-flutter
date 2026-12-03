/// Supported units for meal portion quantities.
enum MealQuantityUnit {
  g('g'),
  ml('ml'),
  serving('serving');

  const MealQuantityUnit(this.label);

  /// Short display label for UI and summaries.
  final String label;

  /// Human-readable pluralized label when displaying a quantity.
  String formatAmount(double amount) {
    final formatted = MealNutritionScaler.formatQuantityNumber(amount);
    if (this == MealQuantityUnit.serving) {
      return amount == 1 ? '$formatted serving' : '$formatted servings';
    }
    return '$formatted $label';
  }
}

/// How nutrition values are entered in the meal form.
enum MealNutritionEntryMode {
  per100,
  total,
}

/// Scaled total nutrition values computed from a base amount and per-100/per-serving values.
class ScaledNutritionTotals {
  const ScaledNutritionTotals({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
}

/// Pure-Dart helpers for meal quantity validation and nutrition scaling.
abstract final class MealNutritionScaler {
  static const double minAmount = 0.0;
  static const double maxAmount = 5000.0;

  /// Formats a quantity cleanly (e.g. `150` instead of `150.0`, `87.5` stays `87.5`).
  static String formatQuantityNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.round().toString();
    }
    final fixed = value.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }

  /// Validates an optional meal amount. Returns `null` if valid.
  static String? validateOptionalAmount(String? raw, {required bool required}) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      return required ? 'Enter an amount between 1 and 5000' : null;
    }
    final value = double.tryParse(trimmed);
    if (value == null || !isValidAmount(value)) {
      return 'Enter an amount between 1 and 5000';
    }
    return null;
  }

  /// Checks whether [amount] is strictly > 0 and <= 5000.
  static bool isValidAmount(double amount) {
    return amount.isFinite && amount > minAmount && amount <= maxAmount;
  }

  /// Rounds a macro value to 1 decimal place.
  static double roundMacro(double value) {
    if (!value.isFinite || value < 0) return 0;
    return (value * 10).round() / 10.0;
  }

  /// Scales per-100 (g or ml) nutrition values by [amount].
  static ScaledNutritionTotals scalePer100({
    required double amount,
    required double caloriesPer100,
    double proteinPer100 = 0,
    double carbsPer100 = 0,
    double fatPer100 = 0,
  }) {
    if (!isValidAmount(amount)) {
      return const ScaledNutritionTotals(
        calories: 0,
        proteinG: 0,
        carbsG: 0,
        fatG: 0,
      );
    }
    final factor = amount / 100.0;
    return ScaledNutritionTotals(
      calories: (caloriesPer100 * factor).round().clamp(0, 100000),
      proteinG: roundMacro(proteinPer100 * factor),
      carbsG: roundMacro(carbsPer100 * factor),
      fatG: roundMacro(fatPer100 * factor),
    );
  }

  /// Scales per-serving nutrition values by [servings].
  static ScaledNutritionTotals scalePerServing({
    required double servings,
    required double caloriesPerServing,
    double proteinPerServing = 0,
    double carbsPerServing = 0,
    double fatPerServing = 0,
  }) {
    if (!isValidAmount(servings)) {
      return const ScaledNutritionTotals(
        calories: 0,
        proteinG: 0,
        carbsG: 0,
        fatG: 0,
      );
    }
    return ScaledNutritionTotals(
      calories: (caloriesPerServing * servings).round().clamp(0, 100000),
      proteinG: roundMacro(proteinPerServing * servings),
      carbsG: roundMacro(carbsPerServing * servings),
      fatG: roundMacro(fatPerServing * servings),
    );
  }

  /// Computes per-100 values from known totals and a positive [amount] (g or ml).
  static ({double calories, double protein, double carbs, double fat})
      derivePer100FromTotals({
    required double amount,
    required int totalCalories,
    required double totalProteinG,
    required double totalCarbsG,
    required double totalFatG,
  }) {
    if (!isValidAmount(amount)) {
      return (calories: 0, protein: 0, carbs: 0, fat: 0);
    }
    final factor = 100.0 / amount;
    return (
      calories: roundMacro(totalCalories * factor),
      protein: roundMacro(totalProteinG * factor),
      carbs: roundMacro(totalCarbsG * factor),
      fat: roundMacro(totalFatG * factor),
    );
  }

  /// Formats a summary string such as `"150 g = 248 kcal, P 46 g, C 0 g, F 5 g"`.
  static String formatTotalSummary({
    required double amount,
    required MealQuantityUnit unit,
    required ScaledNutritionTotals totals,
  }) {
    final amountStr = unit.formatAmount(amount);
    final p = formatQuantityNumber(totals.proteinG);
    final c = formatQuantityNumber(totals.carbsG);
    final f = formatQuantityNumber(totals.fatG);
    return '$amountStr = ${totals.calories} kcal, P $p g, C $c g, F $f g';
  }
}
