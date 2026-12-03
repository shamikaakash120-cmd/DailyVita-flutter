import '../../domain/meal_nutrition_scaler.dart';
import 'food_library.dart';

/// Common food preset for one-tap quick filling in [MealFormScreen].
class QuickAddFood {
  const QuickAddFood({
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.defaultAmount,
    this.defaultUnit,
    this.caloriesPer100,
    this.proteinPer100,
    this.carbsPer100,
    this.fatPer100,
    this.servingSizeG,
    this.libraryId,
  });

  factory QuickAddFood.fromFoodItem(FoodItem item) {
    final scaled = item.scaleFor(item.defaultAmount, item.defaultUnit);
    return QuickAddFood(
      libraryId: item.id,
      name: item.name,
      calories: scaled.calories,
      proteinG: scaled.proteinG,
      carbsG: scaled.carbsG,
      fatG: scaled.fatG,
      defaultAmount: item.defaultAmount,
      defaultUnit: item.defaultUnit,
      caloriesPer100: item.caloriesPer100,
      proteinPer100: item.proteinPer100,
      carbsPer100: item.carbsPer100,
      fatPer100: item.fatPer100,
      servingSizeG: item.servingSizeG,
    );
  }

  final String? libraryId;
  final String name;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double? defaultAmount;
  final MealQuantityUnit? defaultUnit;
  final double? caloriesPer100;
  final double? proteinPer100;
  final double? carbsPer100;
  final double? fatPer100;
  final double? servingSizeG;
}

/// Curated quick-add foods backed by [FoodLibrary].
class QuickAddFoods {
  const QuickAddFoods._();

  static List<QuickAddFood> get items => FoodLibrary.quickAddItems
      .map(QuickAddFood.fromFoodItem)
      .toList(growable: false);
}
