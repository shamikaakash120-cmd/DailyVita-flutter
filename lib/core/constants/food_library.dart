import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/meal_nutrition_scaler.dart';

/// Categories for foods in [FoodLibrary].
enum FoodCategory {
  all('All'),
  proteins('Proteins'),
  grainsAndRice('Grains & Rice'),
  sriLankan('Sri Lankan'),
  fruits('Fruits'),
  dairy('Dairy'),
  drinks('Drinks'),
  snacks('Snacks');

  const FoodCategory(this.label);
  final String label;
}

/// A food item with approximate nutritional values per 100 g/ml (or per serving)
/// and a default portion size.
///
/// Note: Nutritional values are approximate standard averages for quick logging.
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.category,
    required this.defaultAmount,
    required this.defaultUnit,
    required this.caloriesPer100,
    required this.proteinPer100,
    required this.carbsPer100,
    required this.fatPer100,
    this.servingSizeG,
    this.isQuickAdd = false,
  });

  final String id;
  final String name;
  final FoodCategory category;
  final double defaultAmount;
  final MealQuantityUnit defaultUnit;

  /// Approximate calories per 100 g or 100 ml (or per 1 serving if [defaultUnit] == serving and [servingSizeG] is null).
  final double caloriesPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatPer100;

  /// Optional gram weight of 1 serving (used when [defaultUnit] is [MealQuantityUnit.serving]).
  final double? servingSizeG;

  /// Whether this item appears in the quick-add row on the meal form.
  final bool isQuickAdd;

  /// Computes scaled totals for [amount] in [unit].
  ScaledNutritionTotals scaleFor(double amount, MealQuantityUnit unit) {
    if (unit == MealQuantityUnit.serving) {
      if (servingSizeG != null) {
        return MealNutritionScaler.scalePer100(
          amount: amount * servingSizeG!,
          caloriesPer100: caloriesPer100,
          proteinPer100: proteinPer100,
          carbsPer100: carbsPer100,
          fatPer100: fatPer100,
        );
      }
      return MealNutritionScaler.scalePerServing(
        servings: amount,
        caloriesPerServing: caloriesPer100,
        proteinPerServing: proteinPer100,
        carbsPerServing: carbsPer100,
        fatPerServing: fatPer100,
      );
    }
    return MealNutritionScaler.scalePer100(
      amount: amount,
      caloriesPer100: caloriesPer100,
      proteinPer100: proteinPer100,
      carbsPer100: carbsPer100,
      fatPer100: fatPer100,
    );
  }
}

/// Curated library of ~40 common and Sri Lankan foods with approximate nutrition.
abstract final class FoodLibrary {
  static const List<FoodItem> items = [
    // Proteins
    FoodItem(
      id: 'chicken_breast',
      name: 'Chicken breast',
      category: FoodCategory.proteins,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 165,
      proteinPer100: 31,
      carbsPer100: 0,
      fatPer100: 3.6,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'boiled_egg',
      name: 'Boiled egg',
      category: FoodCategory.proteins,
      defaultAmount: 1,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 155,
      proteinPer100: 12.6,
      carbsPer100: 1.1,
      fatPer100: 10.6,
      servingSizeG: 50,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'tuna',
      name: 'Tuna',
      category: FoodCategory.proteins,
      defaultAmount: 100,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 130,
      proteinPer100: 28,
      carbsPer100: 0,
      fatPer100: 1,
    ),
    FoodItem(
      id: 'salmon',
      name: 'Salmon',
      category: FoodCategory.proteins,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 208,
      proteinPer100: 20,
      carbsPer100: 0,
      fatPer100: 13,
    ),
    FoodItem(
      id: 'tofu',
      name: 'Tofu',
      category: FoodCategory.proteins,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 76,
      proteinPer100: 8,
      carbsPer100: 1.9,
      fatPer100: 4.8,
    ),
    FoodItem(
      id: 'paneer',
      name: 'Paneer',
      category: FoodCategory.proteins,
      defaultAmount: 100,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 265,
      proteinPer100: 18.3,
      carbsPer100: 1.2,
      fatPer100: 20.8,
    ),
    FoodItem(
      id: 'chickpeas',
      name: 'Boiled chickpeas',
      category: FoodCategory.proteins,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 164,
      proteinPer100: 8.9,
      carbsPer100: 27.4,
      fatPer100: 2.6,
    ),

    // Grains & Rice
    FoodItem(
      id: 'steamed_rice',
      name: 'Steamed white rice',
      category: FoodCategory.grainsAndRice,
      defaultAmount: 200,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 130,
      proteinPer100: 2.7,
      carbsPer100: 28.2,
      fatPer100: 0.3,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'brown_rice',
      name: 'Brown rice',
      category: FoodCategory.grainsAndRice,
      defaultAmount: 200,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 112,
      proteinPer100: 2.6,
      carbsPer100: 23.5,
      fatPer100: 0.9,
    ),
    FoodItem(
      id: 'oats',
      name: 'Oats',
      category: FoodCategory.grainsAndRice,
      defaultAmount: 50,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 389,
      proteinPer100: 16.9,
      carbsPer100: 66.3,
      fatPer100: 6.9,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'bread_slice',
      name: 'Whole wheat bread',
      category: FoodCategory.grainsAndRice,
      defaultAmount: 2,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 247,
      proteinPer100: 13,
      carbsPer100: 41,
      fatPer100: 3.4,
      servingSizeG: 30,
    ),
    FoodItem(
      id: 'chapati',
      name: 'Chapati / Roti',
      category: FoodCategory.grainsAndRice,
      defaultAmount: 2,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 297,
      proteinPer100: 9.8,
      carbsPer100: 55.8,
      fatPer100: 3.7,
      servingSizeG: 40,
    ),
    FoodItem(
      id: 'pasta',
      name: 'Cooked pasta',
      category: FoodCategory.grainsAndRice,
      defaultAmount: 200,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 131,
      proteinPer100: 5,
      carbsPer100: 25,
      fatPer100: 1.1,
    ),

    // Sri Lankan
    FoodItem(
      id: 'dhal_curry',
      name: 'Dhal curry (Parippu)',
      category: FoodCategory.sriLankan,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 116,
      proteinPer100: 6.8,
      carbsPer100: 15.2,
      fatPer100: 3.2,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'kottu_roti',
      name: 'Chicken kottu',
      category: FoodCategory.sriLankan,
      defaultAmount: 300,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 195,
      proteinPer100: 9.5,
      carbsPer100: 22.0,
      fatPer100: 7.5,
    ),
    FoodItem(
      id: 'string_hoppers',
      name: 'String hoppers (Indiappa)',
      category: FoodCategory.sriLankan,
      defaultAmount: 5,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 175,
      proteinPer100: 3.5,
      carbsPer100: 38.0,
      fatPer100: 0.8,
      servingSizeG: 25,
    ),
    FoodItem(
      id: 'hoppers',
      name: 'Plain hopper (Appa)',
      category: FoodCategory.sriLankan,
      defaultAmount: 2,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 190,
      proteinPer100: 3.8,
      carbsPer100: 32.0,
      fatPer100: 5.0,
      servingSizeG: 45,
    ),
    FoodItem(
      id: 'egg_hopper',
      name: 'Egg hopper',
      category: FoodCategory.sriLankan,
      defaultAmount: 1,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 185,
      proteinPer100: 8.2,
      carbsPer100: 19.5,
      fatPer100: 8.0,
      servingSizeG: 95,
    ),
    FoodItem(
      id: 'pol_sambol',
      name: 'Pol sambol',
      category: FoodCategory.sriLankan,
      defaultAmount: 30,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 295,
      proteinPer100: 3.0,
      carbsPer100: 10.0,
      fatPer100: 27.0,
    ),
    FoodItem(
      id: 'fish_curry',
      name: 'Sri Lankan fish curry',
      category: FoodCategory.sriLankan,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 135,
      proteinPer100: 17.5,
      carbsPer100: 3.0,
      fatPer100: 5.8,
    ),
    FoodItem(
      id: 'chicken_curry',
      name: 'Sri Lankan chicken curry',
      category: FoodCategory.sriLankan,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 168,
      proteinPer100: 18.0,
      carbsPer100: 4.5,
      fatPer100: 8.5,
    ),
    FoodItem(
      id: 'kiribath',
      name: 'Kiribath (Milk rice)',
      category: FoodCategory.sriLankan,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 178,
      proteinPer100: 3.1,
      carbsPer100: 28.5,
      fatPer100: 5.6,
    ),
    FoodItem(
      id: 'pol_roti',
      name: 'Pol roti',
      category: FoodCategory.sriLankan,
      defaultAmount: 2,
      defaultUnit: MealQuantityUnit.serving,
      caloriesPer100: 280,
      proteinPer100: 5.5,
      carbsPer100: 40.0,
      fatPer100: 10.8,
      servingSizeG: 65,
    ),

    // Fruits
    FoodItem(
      id: 'banana',
      name: 'Banana',
      category: FoodCategory.fruits,
      defaultAmount: 120,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 89,
      proteinPer100: 1.1,
      carbsPer100: 22.8,
      fatPer100: 0.3,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'apple',
      name: 'Apple',
      category: FoodCategory.fruits,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 52,
      proteinPer100: 0.3,
      carbsPer100: 13.8,
      fatPer100: 0.2,
    ),
    FoodItem(
      id: 'papaya',
      name: 'Papaya',
      category: FoodCategory.fruits,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 43,
      proteinPer100: 0.5,
      carbsPer100: 10.8,
      fatPer100: 0.3,
    ),
    FoodItem(
      id: 'mango',
      name: 'Mango',
      category: FoodCategory.fruits,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 60,
      proteinPer100: 0.8,
      carbsPer100: 15.0,
      fatPer100: 0.4,
    ),
    FoodItem(
      id: 'avocado',
      name: 'Avocado',
      category: FoodCategory.fruits,
      defaultAmount: 100,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 160,
      proteinPer100: 2.0,
      carbsPer100: 8.5,
      fatPer100: 14.7,
    ),

    // Dairy
    FoodItem(
      id: 'milk',
      name: 'Whole milk',
      category: FoodCategory.dairy,
      defaultAmount: 250,
      defaultUnit: MealQuantityUnit.ml,
      caloriesPer100: 61,
      proteinPer100: 3.2,
      carbsPer100: 4.8,
      fatPer100: 3.3,
      isQuickAdd: true,
    ),
    FoodItem(
      id: 'greek_yogurt',
      name: 'Greek yogurt',
      category: FoodCategory.dairy,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 97,
      proteinPer100: 9.0,
      carbsPer100: 3.6,
      fatPer100: 5.0,
    ),
    FoodItem(
      id: 'curd',
      name: 'Buffalo curd (Meekiri)',
      category: FoodCategory.dairy,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 98,
      proteinPer100: 4.0,
      carbsPer100: 4.5,
      fatPer100: 7.0,
    ),
    FoodItem(
      id: 'cheddar',
      name: 'Cheddar cheese',
      category: FoodCategory.dairy,
      defaultAmount: 30,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 403,
      proteinPer100: 24.9,
      carbsPer100: 1.3,
      fatPer100: 33.1,
    ),

    // Drinks
    FoodItem(
      id: 'protein_shake',
      name: 'Protein shake',
      category: FoodCategory.drinks,
      defaultAmount: 300,
      defaultUnit: MealQuantityUnit.ml,
      caloriesPer100: 53,
      proteinPer100: 10.0,
      carbsPer100: 1.7,
      fatPer100: 0.8,
    ),
    FoodItem(
      id: 'king_coconut',
      name: 'King coconut water (Thambili)',
      category: FoodCategory.drinks,
      defaultAmount: 300,
      defaultUnit: MealQuantityUnit.ml,
      caloriesPer100: 19,
      proteinPer100: 0.7,
      carbsPer100: 3.7,
      fatPer100: 0.2,
    ),
    FoodItem(
      id: 'milk_tea',
      name: 'Ceylon milk tea',
      category: FoodCategory.drinks,
      defaultAmount: 200,
      defaultUnit: MealQuantityUnit.ml,
      caloriesPer100: 45,
      proteinPer100: 1.5,
      carbsPer100: 6.5,
      fatPer100: 1.4,
    ),
    FoodItem(
      id: 'orange_juice',
      name: 'Fresh orange juice',
      category: FoodCategory.drinks,
      defaultAmount: 250,
      defaultUnit: MealQuantityUnit.ml,
      caloriesPer100: 45,
      proteinPer100: 0.7,
      carbsPer100: 10.4,
      fatPer100: 0.2,
    ),

    // Snacks
    FoodItem(
      id: 'peanut_butter',
      name: 'Peanut butter',
      category: FoodCategory.snacks,
      defaultAmount: 20,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 588,
      proteinPer100: 25.1,
      carbsPer100: 20.0,
      fatPer100: 50.4,
    ),
    FoodItem(
      id: 'almonds',
      name: 'Almonds',
      category: FoodCategory.snacks,
      defaultAmount: 30,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 579,
      proteinPer100: 21.2,
      carbsPer100: 21.6,
      fatPer100: 49.9,
    ),
    FoodItem(
      id: 'mixed_salad',
      name: 'Garden salad',
      category: FoodCategory.snacks,
      defaultAmount: 150,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 33,
      proteinPer100: 1.5,
      carbsPer100: 6.0,
      fatPer100: 0.3,
    ),
    FoodItem(
      id: 'dark_chocolate',
      name: 'Dark chocolate (70%)',
      category: FoodCategory.snacks,
      defaultAmount: 25,
      defaultUnit: MealQuantityUnit.g,
      caloriesPer100: 598,
      proteinPer100: 7.8,
      carbsPer100: 45.9,
      fatPer100: 42.6,
    ),
  ];

  /// Top quick-add items for the meal form shortcut row.
  static List<FoodItem> get quickAddItems =>
      items.where((item) => item.isQuickAdd).toList(growable: false);

  /// Searches [items] by substring match and optional [category].
  static List<FoodItem> search({
    String query = '',
    FoodCategory category = FoodCategory.all,
  }) {
    final normalized = query.trim().toLowerCase();
    return items.where((item) {
      if (category != FoodCategory.all && item.category != category) {
        return false;
      }
      if (normalized.isEmpty) return true;
      return item.name.toLowerCase().contains(normalized) ||
          item.category.label.toLowerCase().contains(normalized);
    }).toList(growable: false);
  }

  /// Looks up a food item by its [id].
  static FoodItem? findById(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }
}

/// Persists the most recently picked food IDs in [SharedPreferences].
class RecentFoodsStore {
  static const String _storageKey = 'dailyvita_recent_food_ids';
  static const int maxRecent = 8;

  static Future<List<FoodItem>> loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final results = <FoodItem>[];
      for (final entry in decoded) {
        if (entry is String) {
          final item = FoodLibrary.findById(entry);
          if (item != null) results.add(item);
        }
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  static Future<void> recordRecent(String foodId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await loadRecent();
    final ids = [
      foodId,
      ...current.where((e) => e.id != foodId).map((e) => e.id),
    ].take(maxRecent).toList(growable: false);
    await prefs.setString(_storageKey, jsonEncode(ids));
  }
}
