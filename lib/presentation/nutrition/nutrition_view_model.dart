import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../domain/goal_calculator.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../../providers/app_providers.dart';

/// Holds the currently selected date for the Nutrition tab.
class SelectedNutritionDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => AppDateUtils.startOfDay(DateTime.now());

  void previousDay() {
    state = state.subtract(const Duration(days: 1));
  }

  void nextDay({DateTime? now}) {
    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    if (!state.isBefore(today)) return;
    final candidate = state.add(const Duration(days: 1));
    state = candidate.isAfter(today) ? today : candidate;
  }

  void setDate(DateTime date, {DateTime? now}) {
    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    final normalized = AppDateUtils.startOfDay(date);
    state = normalized.isAfter(today) ? today : normalized;
  }
}

final NotifierProvider<SelectedNutritionDateNotifier, DateTime>
    selectedNutritionDateProvider =
    NotifierProvider<SelectedNutritionDateNotifier, DateTime>(
  SelectedNutritionDateNotifier.new,
);

/// Immutable state for a single day in [NutritionScreen].
class NutritionDayState {
  const NutritionDayState({
    required this.selectedDate,
    required this.meals,
    required this.groupedMeals,
    required this.totalCalories,
    required this.calorieGoal,
    required this.remainingCalories,
    required this.overCalories,
    required this.isOver110Percent,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    this.proteinGoalG = 125,
    this.carbsGoalG = 250,
    this.fatGoalG = 56,
    this.totalFoodGrams = 0.0,
  });

  final DateTime selectedDate;
  final List<Meal> meals;
  final Map<MealType, List<Meal>> groupedMeals;
  final int totalCalories;
  final int calorieGoal;
  final int remainingCalories;
  final int overCalories;
  final bool isOver110Percent;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final int proteinGoalG;
  final int carbsGoalG;
  final int fatGoalG;
  final double totalFoodGrams;

  bool isNextDayEnabled({DateTime? now}) {
    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    return AppDateUtils.startOfDay(selectedDate).isBefore(today);
  }

  String formattedDateLabel({DateTime? now}) {
    final today = AppDateUtils.startOfDay(now ?? DateTime.now());
    final selected = AppDateUtils.startOfDay(selectedDate);
    final diff = today.difference(selected).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('EEE, d MMM').format(selected);
  }
}

/// Pure mapper & coordinator for [NutritionScreen].
class NutritionViewModel {
  const NutritionViewModel._();

  static NutritionDayState buildState({
    required DateTime selectedDate,
    required List<Meal> meals,
    required UserGoal? goals,
  }) {
    final calorieGoal = goals?.calorieGoal ?? 2000;
    var totalCalories = 0;
    var totalProteinG = 0.0;
    var totalCarbsG = 0.0;
    var totalFatG = 0.0;
    var totalFoodGrams = 0.0;

    final grouped = <MealType, List<Meal>>{};
    for (final meal in meals) {
      totalCalories += meal.calories;
      totalProteinG += meal.proteinG;
      totalCarbsG += meal.carbsG;
      totalFatG += meal.fatG;
      if (meal.quantityAmount != null &&
          (meal.quantityUnit == null ||
              meal.quantityUnit == MealQuantityUnit.g)) {
        totalFoodGrams += meal.quantityAmount!;
      }
      grouped.putIfAbsent(meal.mealType, () => []).add(meal);
    }

    final remaining = calorieGoal <= 0
        ? 0
        : (calorieGoal - totalCalories).clamp(0, calorieGoal);
    final over = totalCalories > calorieGoal ? totalCalories - calorieGoal : 0;
    final isOver110 =
        calorieGoal > 0 && totalCalories > (calorieGoal * 1.1);
    final defaultMacros = GoalCalculator.defaultMacrosForCalories(calorieGoal);

    return NutritionDayState(
      selectedDate: AppDateUtils.startOfDay(selectedDate),
      meals: meals,
      groupedMeals: grouped,
      totalCalories: totalCalories,
      calorieGoal: calorieGoal,
      remainingCalories: remaining,
      overCalories: over,
      isOver110Percent: isOver110,
      totalProteinG: totalProteinG,
      totalCarbsG: totalCarbsG,
      totalFatG: totalFatG,
      proteinGoalG: goals?.proteinGoalG ?? defaultMacros.proteinG,
      carbsGoalG: goals?.carbsGoalG ?? defaultMacros.carbsG,
      fatGoalG: goals?.fatGoalG ?? defaultMacros.fatG,
      totalFoodGrams: totalFoodGrams,
    );
  }
}

final StreamProvider<NutritionDayState> nutritionDayProvider =
    StreamProvider<NutritionDayState>(
  retry: (_, _) => null,
  (ref) {
    final selectedDate = ref.watch(selectedNutritionDateProvider);
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) {
      return Stream<NutritionDayState>.value(
        NutritionViewModel.buildState(
          selectedDate: selectedDate,
          meals: const [],
          goals: null,
        ),
      );
    }

    return _combineTwo<List<Meal>, UserGoal?, NutritionDayState>(
      ref.watch(mealRepositoryProvider).watchMealsForDay(userId, selectedDate),
      ref.watch(goalsRepositoryProvider).watchGoals(userId),
      (meals, goals) => NutritionViewModel.buildState(
        selectedDate: selectedDate,
        meals: meals,
        goals: goals,
      ),
    );
  },
);

class NutritionActions {
  const NutritionActions(this._ref);

  final Ref _ref;

  Future<Result<void>> deleteMeal(String mealId) {
    return _ref.read(mealRepositoryProvider).deleteMeal(mealId);
  }

  Future<Result<void>> restoreMeal(String mealId) {
    return _ref.read(mealRepositoryProvider).restoreMeal(mealId);
  }
}

final Provider<NutritionActions> nutritionActionsProvider =
    Provider<NutritionActions>((ref) => NutritionActions(ref));

Stream<R> _combineTwo<A, B, R>(
  Stream<A> sA,
  Stream<B> sB,
  R Function(A, B) combiner,
) {
  late StreamController<R> controller;
  StreamSubscription<A>? subA;
  StreamSubscription<B>? subB;
  A? latestA;
  B? latestB;
  var hasA = false;
  var hasB = false;

  void tryEmit() {
    if (hasA && hasB && !controller.isClosed) {
      controller.add(combiner(latestA as A, latestB as B));
    }
  }

  controller = StreamController<R>(
    onListen: () {
      subA = sA.listen((v) {
        latestA = v;
        hasA = true;
        tryEmit();
      }, onError: controller.addError);
      subB = sB.listen((v) {
        latestB = v;
        hasB = true;
        tryEmit();
      }, onError: controller.addError);
    },
    onCancel: () async {
      await subA?.cancel();
      await subB?.cancel();
    },
  );

  return controller.stream;
}
