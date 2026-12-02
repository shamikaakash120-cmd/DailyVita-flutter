/// Common food preset for one-tap quick filling in [MealFormScreen].
class QuickAddFood {
  const QuickAddFood({
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final String name;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
}

/// Curated list of 15 common foods for quick meal entry.
class QuickAddFoods {
  const QuickAddFoods._();

  static const List<QuickAddFood> items = [
    QuickAddFood(name: 'Banana', calories: 105, proteinG: 1.3, carbsG: 27, fatG: 0.4),
    QuickAddFood(name: 'Boiled egg', calories: 78, proteinG: 6.3, carbsG: 0.6, fatG: 5.3),
    QuickAddFood(name: 'Rice 1 cup', calories: 205, proteinG: 4.3, carbsG: 44.5, fatG: 0.4),
    QuickAddFood(name: 'Chicken breast', calories: 165, proteinG: 31, carbsG: 0, fatG: 3.6),
    QuickAddFood(name: 'Oats 1 cup', calories: 150, proteinG: 5, carbsG: 27, fatG: 3),
    QuickAddFood(name: 'Apple', calories: 95, proteinG: 0.5, carbsG: 25, fatG: 0.3),
    QuickAddFood(name: 'Milk 1 cup', calories: 120, proteinG: 8, carbsG: 12, fatG: 4.8),
    QuickAddFood(name: 'Bread slice', calories: 80, proteinG: 3, carbsG: 15, fatG: 1),
    QuickAddFood(name: 'Dhal 1 cup', calories: 230, proteinG: 18, carbsG: 40, fatG: 0.8),
    QuickAddFood(name: 'Yogurt', calories: 100, proteinG: 10, carbsG: 6, fatG: 3.5),
    QuickAddFood(name: 'Peanut butter 1 tbsp', calories: 95, proteinG: 4, carbsG: 3, fatG: 8),
    QuickAddFood(name: 'Salad', calories: 50, proteinG: 2, carbsG: 9, fatG: 0.5),
    QuickAddFood(name: 'Tuna', calories: 130, proteinG: 28, carbsG: 0, fatG: 1),
    QuickAddFood(name: 'Avocado', calories: 240, proteinG: 3, carbsG: 12, fatG: 22),
    QuickAddFood(name: 'Protein shake', calories: 160, proteinG: 30, carbsG: 5, fatG: 2.5),
  ];
}
