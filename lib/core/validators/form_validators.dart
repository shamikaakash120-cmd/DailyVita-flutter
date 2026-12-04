import '../../domain/goal_calculator.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../utils/units_formatter.dart';

/// Reusable pure form validators enforcing clean input across DailyVita forms.
class FormValidators {
  const FormValidators._();

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _digitRegex = RegExp(r'\d');

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? fullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Full name is required';
    }
    if (value.trim().length < 2) {
      return 'Full name must be at least 2 characters';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!_digitRegex.hasMatch(value)) {
      return 'Password must include at least one number';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != password) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String? positiveInt(String? value, {String label = 'Value'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed <= 0) {
      return '$label must be a positive whole number';
    }
    return null;
  }

  static String? positiveDouble(String? value, {String label = 'Value'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) {
      return '$label must be greater than zero';
    }
    return null;
  }

  static String? workoutName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Workout name is required';
    }
    final length = value.trim().length;
    if (length < 2 || length > 50) {
      return 'Workout name must be between 2 and 50 characters';
    }
    return null;
  }

  static String? workoutDuration(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Duration is required';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null) {
      return 'Enter a whole number of minutes';
    }
    if (parsed < 1) {
      return 'Duration must be at least 1 minute';
    }
    if (parsed > 600) {
      return 'Duration cannot exceed 600 minutes';
    }
    return null;
  }

  static String? workoutNotes(String? value) {
    if (value != null && value.trim().length > 300) {
      return 'Notes cannot exceed 300 characters';
    }
    return null;
  }

  static String? exerciseName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Exercise name is required';
    }
    return null;
  }

  static String? exerciseSets(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Sets is required';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 20) {
      return 'Sets must be between 1 and 20';
    }
    return null;
  }

  static String? exerciseReps(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Reps is required';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 100) {
      return 'Reps must be between 1 and 100';
    }
    return null;
  }

  static String? exerciseWeightKg(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Weight is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 500) {
      return 'Weight must be between 0 and 500 kg';
    }
    return null;
  }

  static String? mealName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Meal name is required';
    }
    final length = value.trim().length;
    if (length < 2 || length > 60) {
      return 'Meal name must be between 2 and 60 characters';
    }
    return null;
  }

  static String? mealCalories(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter a value between 1 and 5000';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 5000) {
      return 'Enter a value between 1 and 5000';
    }
    return null;
  }

  static String? mealMacroG(String? value, {String label = 'Value'}) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 1000) {
      return '$label must be between 0 and 1000 g';
    }
    return null;
  }

  static String? mealNotes(String? value) {
    if (value != null && value.trim().length > 300) {
      return 'Notes cannot exceed 300 characters';
    }
    return null;
  }

  static String? notInFuture(DateTime dateTime, {DateTime? now}) {
    if (dateTime.isAfter(now ?? DateTime.now())) {
      return 'Date and time cannot be in the future';
    }
    return null;
  }

  static String? displayName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Display name is required';
    }
    if (trimmed.length < 2 || trimmed.length > 50) {
      return 'Name must be between 2 and 50 characters';
    }
    return null;
  }

  static String? calorieGoal(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter a whole number between 800 and 6000';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 800 || parsed > 6000) {
      return 'Enter a whole number between 800 and 6000';
    }
    return null;
  }

  static String? waterGoal(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter a whole number between 1 and 20';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 20) {
      return 'Enter a whole number between 1 and 20';
    }
    return null;
  }

  static String? sleepGoal(double value) {
    if (value < 4.0 || value > 12.0) {
      return 'Sleep goal must be between 4 and 12 hours';
    }
    final doubled = value * 2;
    if ((doubled - doubled.roundToDouble()).abs() > 0.001) {
      return 'Sleep goal must be in 0.5 hour steps';
    }
    return null;
  }

  static String? bodyWeightKg(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 30 || parsed > 300) {
      return 'Body weight must be between 30 and 300 kg';
    }
    return null;
  }

  static String? distanceKm(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Distance is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0.1 || parsed > 500) {
      return 'Distance must be between 0.1 and 500 km';
    }
    return null;
  }

  static String? distanceDurationMin(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Duration is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 1440) {
      return 'Duration must be between 1 and 1440 min';
    }
    return null;
  }

  static String? timedDurationMin(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Duration is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 600) {
      return 'Duration must be between 1 and 600 min';
    }
    return null;
  }

  static String? optionalHoldCount(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 50) {
      return 'Holds must be between 1 and 50';
    }
    return null;
  }

  static String? optionalHoldSeconds(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1 || parsed > 3600) {
      return 'Seconds per hold must be between 1 and 3600';
    }
    return null;
  }

  static String? mealAmount(String? value, {bool required = false}) {
    return MealNutritionScaler.validateOptionalAmount(
      value,
      required: required,
    );
  }

  static String? per100Calories(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Calories per 100 is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 1000) {
      return 'Enter between 0 and 1000 kcal';
    }
    return null;
  }

  static String? per100Macro(String? value, {String label = 'Macro'}) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 100) {
      return '$label per 100 must be between 0 and 100 g';
    }
    return null;
  }

  static String? birthYear(String? value, {int? currentYear}) {
    if (value == null || value.trim().isEmpty) {
      return 'Birth year is required';
    }
    final parsed = int.tryParse(value.trim());
    final nowYear = currentYear ?? DateTime.now().year;
    if (parsed == null) {
      return 'Enter a valid 4-digit year';
    }
    final age = nowYear - parsed;
    if (age < GoalCalculator.minAge || age > GoalCalculator.maxAge) {
      return 'Age must be between ${GoalCalculator.minAge} and ${GoalCalculator.maxAge}';
    }
    return null;
  }

  static String? heightCm(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Height is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null ||
        parsed < GoalCalculator.minHeightCm ||
        parsed > GoalCalculator.maxHeightCm) {
      return 'Height must be between 100 and 250 cm';
    }
    return null;
  }

  static String? requiredBodyWeight(String? value, WeightUnit unit) {
    if (value == null || value.trim().isEmpty) {
      return 'Weight is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return 'Enter a valid weight';
    }
    final kg = UnitsFormatter.displayToKg(parsed, unit);
    if (kg < GoalCalculator.minWeightKg || kg > GoalCalculator.maxWeightKg) {
      if (unit == WeightUnit.kg) {
        return 'Weight must be between 30 and 300 kg';
      }
      final minLb = UnitsFormatter.kgToDisplay(GoalCalculator.minWeightKg, unit);
      final maxLb = UnitsFormatter.kgToDisplay(GoalCalculator.maxWeightKg, unit);
      return 'Weight must be between $minLb and $maxLb lb';
    }
    return null;
  }

  static String? macroGoalG(String? value, {required String label}) {
    if (value == null || value.trim().isEmpty) {
      return '$label goal is required';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 1000) {
      return '$label goal must be between 0 and 1000 g';
    }
    return null;
  }
}
