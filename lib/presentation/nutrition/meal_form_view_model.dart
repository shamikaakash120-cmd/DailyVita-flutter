import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/food_library.dart';
import '../../core/constants/quick_add_foods.dart';
import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../../providers/app_providers.dart';

@immutable
class MealFormArgs {
  const MealFormArgs({
    this.mealId,
    this.initialDate,
    this.isPlanMode = false,
  });

  final String? mealId;
  final DateTime? initialDate;
  final bool isPlanMode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MealFormArgs &&
          runtimeType == other.runtimeType &&
          mealId == other.mealId &&
          initialDate == other.initialDate &&
          isPlanMode == other.isPlanMode;

  @override
  int get hashCode => Object.hash(mealId, initialDate, isPlanMode);
}

/// Immutable form state for adding or editing a meal (or planned meal).
class MealFormState {
  const MealFormState({
    this.mealId,
    this.existingMeal,
    this.existingPlannedMeal,
    this.isPlanMode = false,
    this.isLoading = false,
    this.isSaving = false,
    this.isDeleting = false,
    this.isDirty = false,
    this.name = '',
    required this.mealType,
    this.quantityAmountText = '',
    this.quantityUnit = MealQuantityUnit.g,
    this.entryMode = MealNutritionEntryMode.total,
    this.per100CaloriesText = '',
    this.per100ProteinText = '',
    this.per100CarbsText = '',
    this.per100FatText = '',
    this.servingSizeG,
    this.caloriesText = '',
    this.proteinText = '',
    this.carbsText = '',
    this.fatText = '',
    this.notes = '',
    required this.loggedAt,
    this.loadError,
  });

  final String? mealId;
  final Meal? existingMeal;
  final PlannedMeal? existingPlannedMeal;
  final bool isPlanMode;
  final bool isLoading;
  final bool isSaving;
  final bool isDeleting;
  final bool isDirty;
  final String name;
  final MealType mealType;
  final String quantityAmountText;
  final MealQuantityUnit quantityUnit;
  final MealNutritionEntryMode entryMode;
  final String per100CaloriesText;
  final String per100ProteinText;
  final String per100CarbsText;
  final String per100FatText;
  final double? servingSizeG;
  final String caloriesText;
  final String proteinText;
  final String carbsText;
  final String fatText;
  final String notes;
  final DateTime loggedAt;
  final String? loadError;

  bool get isEditMode => mealId != null;

  double? get parsedAmount {
    final trimmed = quantityAmountText.trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  ScaledNutritionTotals get liveTotals => ScaledNutritionTotals(
        calories: int.tryParse(caloriesText.trim()) ?? 0,
        proteinG: double.tryParse(proteinText.trim()) ?? 0,
        carbsG: double.tryParse(carbsText.trim()) ?? 0,
        fatG: double.tryParse(fatText.trim()) ?? 0,
      );

  MealFormState copyWith({
    Meal? existingMeal,
    PlannedMeal? existingPlannedMeal,
    bool? isLoading,
    bool? isSaving,
    bool? isDeleting,
    bool? isDirty,
    String? name,
    MealType? mealType,
    String? quantityAmountText,
    MealQuantityUnit? quantityUnit,
    MealNutritionEntryMode? entryMode,
    String? per100CaloriesText,
    String? per100ProteinText,
    String? per100CarbsText,
    String? per100FatText,
    double? servingSizeG,
    bool clearServingSizeG = false,
    String? caloriesText,
    String? proteinText,
    String? carbsText,
    String? fatText,
    String? notes,
    DateTime? loggedAt,
    String? loadError,
  }) {
    return MealFormState(
      mealId: mealId,
      existingMeal: existingMeal ?? this.existingMeal,
      existingPlannedMeal: existingPlannedMeal ?? this.existingPlannedMeal,
      isPlanMode: isPlanMode,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isDeleting: isDeleting ?? this.isDeleting,
      isDirty: isDirty ?? this.isDirty,
      name: name ?? this.name,
      mealType: mealType ?? this.mealType,
      quantityAmountText: quantityAmountText ?? this.quantityAmountText,
      quantityUnit: quantityUnit ?? this.quantityUnit,
      entryMode: entryMode ?? this.entryMode,
      per100CaloriesText: per100CaloriesText ?? this.per100CaloriesText,
      per100ProteinText: per100ProteinText ?? this.per100ProteinText,
      per100CarbsText: per100CarbsText ?? this.per100CarbsText,
      per100FatText: per100FatText ?? this.per100FatText,
      servingSizeG:
          clearServingSizeG ? null : (servingSizeG ?? this.servingSizeG),
      caloriesText: caloriesText ?? this.caloriesText,
      proteinText: proteinText ?? this.proteinText,
      carbsText: carbsText ?? this.carbsText,
      fatText: fatText ?? this.fatText,
      notes: notes ?? this.notes,
      loggedAt: loggedAt ?? this.loggedAt,
      loadError: loadError,
    );
  }
}

/// ViewModel managing add/edit meal state, quick-add presets, scaling, and Drift writes.
class MealFormNotifier extends Notifier<MealFormState> {
  MealFormNotifier(this.args);

  final MealFormArgs args;
  bool _loaded = false;

  static MealType defaultMealTypeForTime(DateTime time) {
    final hour = time.hour;
    if (hour < 11) return MealType.breakfast;
    if (hour < 15) return MealType.lunch;
    if (hour < 21) return MealType.dinner;
    return MealType.snack;
  }

  @override
  MealFormState build() {
    final now = DateTime.now();
    final baseDate = args.initialDate ?? now;
    final initialLoggedAt = DateTime(
      baseDate.year,
      baseDate.month,
      baseDate.day,
      now.hour,
      now.minute,
    );
    final safeLoggedAt =
        !args.isPlanMode && initialLoggedAt.isAfter(now) ? now : initialLoggedAt;

    final initial = MealFormState(
      mealId: args.mealId,
      isPlanMode: args.isPlanMode,
      isLoading: args.mealId != null,
      mealType: defaultMealTypeForTime(now),
      loggedAt: safeLoggedAt,
    );

    if (args.mealId != null && !_loaded) {
      _loaded = true;
      Future<void>.microtask(_loadMeal);
    }
    return initial;
  }

  Future<void> _loadMeal() async {
    final id = args.mealId;
    if (id == null) return;
    try {
      if (args.isPlanMode) {
        final planned =
            await ref.read(plannedMealRepositoryProvider).getById(id);
        if (planned == null) {
          state = state.copyWith(
            isLoading: false,
            loadError: 'Planned meal not found.',
          );
          return;
        }
        state = state.copyWith(
          isLoading: false,
          existingPlannedMeal: planned,
          name: planned.name,
          mealType: planned.mealType,
          quantityAmountText: planned.quantityAmount != null
              ? MealNutritionScaler.formatQuantityNumber(
                  planned.quantityAmount!,
                )
              : '',
          quantityUnit: planned.quantityUnit ?? MealQuantityUnit.g,
          entryMode: MealNutritionEntryMode.total,
          caloriesText: '${planned.calories}',
          proteinText: _formatMacro(planned.proteinG),
          carbsText: _formatMacro(planned.carbsG),
          fatText: _formatMacro(planned.fatG),
          loggedAt: planned.plannedDate,
        );
        return;
      }

      final meal = await ref.read(mealRepositoryProvider).getMealById(id);
      if (meal == null) {
        state = state.copyWith(isLoading: false, loadError: 'Meal not found.');
        return;
      }
      state = state.copyWith(
        isLoading: false,
        existingMeal: meal,
        name: meal.name,
        mealType: meal.mealType,
        quantityAmountText: meal.quantityAmount != null
            ? MealNutritionScaler.formatQuantityNumber(meal.quantityAmount!)
            : '',
        quantityUnit: meal.quantityUnit ?? MealQuantityUnit.g,
        entryMode: MealNutritionEntryMode.total,
        caloriesText: '${meal.calories}',
        proteinText: _formatMacro(meal.proteinG),
        carbsText: _formatMacro(meal.carbsG),
        fatText: _formatMacro(meal.fatG),
        notes: meal.notes ?? '',
        loggedAt: meal.loggedAt,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        loadError: 'Could not load meal details.',
      );
    }
  }

  String _formatMacro(double value) {
    if (value <= 0) return '';
    return MealNutritionScaler.formatQuantityNumber(
      MealNutritionScaler.roundMacro(value),
    );
  }

  MealFormState _recalculateTotals(MealFormState next) {
    if (next.entryMode != MealNutritionEntryMode.per100) return next;
    final amount = next.parsedAmount;
    if (amount == null || !MealNutritionScaler.isValidAmount(amount)) {
      return next.copyWith(
        caloriesText: '',
        proteinText: '',
        carbsText: '',
        fatText: '',
      );
    }
    final calPer100 = double.tryParse(next.per100CaloriesText.trim()) ?? 0;
    final pPer100 = double.tryParse(next.per100ProteinText.trim()) ?? 0;
    final cPer100 = double.tryParse(next.per100CarbsText.trim()) ?? 0;
    final fPer100 = double.tryParse(next.per100FatText.trim()) ?? 0;

    final ScaledNutritionTotals totals;
    if (next.quantityUnit == MealQuantityUnit.serving) {
      if (next.servingSizeG != null) {
        totals = MealNutritionScaler.scalePer100(
          amount: amount * next.servingSizeG!,
          caloriesPer100: calPer100,
          proteinPer100: pPer100,
          carbsPer100: cPer100,
          fatPer100: fPer100,
        );
      } else {
        totals = MealNutritionScaler.scalePerServing(
          servings: amount,
          caloriesPerServing: calPer100,
          proteinPerServing: pPer100,
          carbsPerServing: cPer100,
          fatPerServing: fPer100,
        );
      }
    } else {
      totals = MealNutritionScaler.scalePer100(
        amount: amount,
        caloriesPer100: calPer100,
        proteinPer100: pPer100,
        carbsPer100: cPer100,
        fatPer100: fPer100,
      );
    }

    return next.copyWith(
      caloriesText: '${totals.calories}',
      proteinText: _formatMacro(totals.proteinG),
      carbsText: _formatMacro(totals.carbsG),
      fatText: _formatMacro(totals.fatG),
    );
  }

  void setName(String value) =>
      state = state.copyWith(name: value, isDirty: true);

  void setMealType(MealType type) =>
      state = state.copyWith(mealType: type, isDirty: true);

  void setQuantityAmountText(String value) {
    final next = state.copyWith(quantityAmountText: value, isDirty: true);
    state = _recalculateTotals(next);
  }

  void setQuantityUnit(MealQuantityUnit unit) {
    final next = state.copyWith(quantityUnit: unit, isDirty: true);
    state = _recalculateTotals(next);
  }

  void setPortionShortcut(double amount) {
    final formatted = MealNutritionScaler.formatQuantityNumber(amount);
    final next = state.copyWith(quantityAmountText: formatted, isDirty: true);
    state = _recalculateTotals(next);
  }

  void stepAmount(double delta) {
    final current = state.parsedAmount ?? 0;
    final minVal = state.quantityUnit == MealQuantityUnit.serving ? 0.5 : 10.0;
    final updated = (current + delta).clamp(minVal, MealNutritionScaler.maxAmount);
    final formatted = MealNutritionScaler.formatQuantityNumber(updated);
    final next = state.copyWith(quantityAmountText: formatted, isDirty: true);
    state = _recalculateTotals(next);
  }

  void setEntryMode(MealNutritionEntryMode mode) {
    if (mode == state.entryMode) return;
    if (mode == MealNutritionEntryMode.per100) {
      var next = state.copyWith(entryMode: mode, isDirty: true);
      final hasPer100 = next.per100CaloriesText.trim().isNotEmpty;
      final amount = next.parsedAmount;
      final totalCal = int.tryParse(next.caloriesText.trim());
      if (!hasPer100 &&
          amount != null &&
          MealNutritionScaler.isValidAmount(amount) &&
          totalCal != null &&
          totalCal > 0) {
        final derived = MealNutritionScaler.derivePer100FromTotals(
          amount: amount,
          totalCalories: totalCal,
          totalProteinG: double.tryParse(next.proteinText.trim()) ?? 0,
          totalCarbsG: double.tryParse(next.carbsText.trim()) ?? 0,
          totalFatG: double.tryParse(next.fatText.trim()) ?? 0,
        );
        next = next.copyWith(
          per100CaloriesText:
              MealNutritionScaler.formatQuantityNumber(derived.calories),
          per100ProteinText: _formatMacro(derived.protein),
          per100CarbsText: _formatMacro(derived.carbs),
          per100FatText: _formatMacro(derived.fat),
        );
      }
      state = _recalculateTotals(next);
    } else {
      state = state.copyWith(entryMode: mode, isDirty: true);
    }
  }

  void setPer100CaloriesText(String value) {
    final next = state.copyWith(
      per100CaloriesText: value,
      clearServingSizeG: true,
      isDirty: true,
    );
    state = _recalculateTotals(next);
  }

  void setPer100ProteinText(String value) {
    final next = state.copyWith(
      per100ProteinText: value,
      clearServingSizeG: true,
      isDirty: true,
    );
    state = _recalculateTotals(next);
  }

  void setPer100CarbsText(String value) {
    final next = state.copyWith(
      per100CarbsText: value,
      clearServingSizeG: true,
      isDirty: true,
    );
    state = _recalculateTotals(next);
  }

  void setPer100FatText(String value) {
    final next = state.copyWith(
      per100FatText: value,
      clearServingSizeG: true,
      isDirty: true,
    );
    state = _recalculateTotals(next);
  }

  void setCaloriesText(String value) => state = state.copyWith(
        caloriesText: value,
        entryMode: MealNutritionEntryMode.total,
        isDirty: true,
      );

  void setProteinText(String value) => state = state.copyWith(
        proteinText: value,
        entryMode: MealNutritionEntryMode.total,
        isDirty: true,
      );

  void setCarbsText(String value) => state = state.copyWith(
        carbsText: value,
        entryMode: MealNutritionEntryMode.total,
        isDirty: true,
      );

  void setFatText(String value) => state = state.copyWith(
        fatText: value,
        entryMode: MealNutritionEntryMode.total,
        isDirty: true,
      );

  void setNotes(String value) =>
      state = state.copyWith(notes: value, isDirty: true);

  void setLoggedAt(DateTime value) =>
      state = state.copyWith(loggedAt: value, isDirty: true);

  void applyFoodItem(FoodItem item) {
    final next = state.copyWith(
      name: item.name,
      quantityAmountText:
          MealNutritionScaler.formatQuantityNumber(item.defaultAmount),
      quantityUnit: item.defaultUnit,
      entryMode: MealNutritionEntryMode.per100,
      per100CaloriesText:
          MealNutritionScaler.formatQuantityNumber(item.caloriesPer100),
      per100ProteinText: _formatMacro(item.proteinPer100),
      per100CarbsText: _formatMacro(item.carbsPer100),
      per100FatText: _formatMacro(item.fatPer100),
      servingSizeG: item.servingSizeG,
      clearServingSizeG: item.servingSizeG == null,
      isDirty: true,
    );
    state = _recalculateTotals(next);
    RecentFoodsStore.recordRecent(item.id);
  }

  void applyQuickAdd(QuickAddFood food) {
    if (food.caloriesPer100 != null &&
        food.defaultAmount != null &&
        food.defaultUnit != null) {
      final next = state.copyWith(
        name: food.name,
        quantityAmountText:
            MealNutritionScaler.formatQuantityNumber(food.defaultAmount!),
        quantityUnit: food.defaultUnit!,
        entryMode: MealNutritionEntryMode.per100,
        per100CaloriesText:
            MealNutritionScaler.formatQuantityNumber(food.caloriesPer100!),
        per100ProteinText: _formatMacro(food.proteinPer100 ?? 0),
        per100CarbsText: _formatMacro(food.carbsPer100 ?? 0),
        per100FatText: _formatMacro(food.fatPer100 ?? 0),
        servingSizeG: food.servingSizeG,
        clearServingSizeG: food.servingSizeG == null,
        isDirty: true,
      );
      state = _recalculateTotals(next);
      if (food.libraryId != null) {
        RecentFoodsStore.recordRecent(food.libraryId!);
      }
      return;
    }

    state = state.copyWith(
      name: food.name,
      entryMode: MealNutritionEntryMode.total,
      caloriesText: '${food.calories}',
      proteinText: _formatMacro(food.proteinG),
      carbsText: _formatMacro(food.carbsG),
      fatText: _formatMacro(food.fatG),
      isDirty: true,
    );
  }

  Future<Result<String>> save() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(AuthException('Please sign in to save your meal.'));
    }

    final calories = int.tryParse(state.caloriesText.trim()) ?? 0;
    final protein = double.tryParse(state.proteinText.trim()) ?? 0.0;
    final carbs = double.tryParse(state.carbsText.trim()) ?? 0.0;
    final fat = double.tryParse(state.fatText.trim()) ?? 0.0;
    final trimmedNotes = state.notes.trim();
    final amount = state.parsedAmount;
    final unit = amount != null ? state.quantityUnit : null;

    state = state.copyWith(isSaving: true);
    final Result<String> result;

    if (args.isPlanMode) {
      final planRepo = ref.read(plannedMealRepositoryProvider);
      if (state.existingPlannedMeal != null) {
        final updateResult = await planRepo.updatePlannedMeal(
          existing: state.existingPlannedMeal!,
          plannedDate: state.loggedAt,
          mealType: state.mealType,
          name: state.name,
          calories: calories,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
          quantityAmount: amount,
          quantityUnit: unit,
        );
        result = updateResult.when(
          success: (_) => Success(state.existingPlannedMeal!.id),
          failure: (err) => Failure(err),
        );
      } else {
        result = await planRepo.addPlannedMeal(
          userId: userId,
          plannedDate: state.loggedAt,
          mealType: state.mealType,
          name: state.name,
          calories: calories,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
          quantityAmount: amount,
          quantityUnit: unit,
        );
      }
    } else {
      final repo = ref.read(mealRepositoryProvider);
      if (state.existingMeal != null) {
        final updateResult = await repo.updateMeal(
          existing: state.existingMeal!,
          name: state.name,
          mealType: state.mealType,
          calories: calories,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
          quantityAmount: amount,
          quantityUnit: unit,
          notes: trimmedNotes.isEmpty ? null : trimmedNotes,
          loggedAt: state.loggedAt,
        );
        result = updateResult.when(
          success: (_) => Success(state.existingMeal!.id),
          failure: (err) => Failure(err),
        );
      } else {
        result = await repo.addMeal(
          userId: userId,
          name: state.name,
          mealType: state.mealType,
          calories: calories,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
          quantityAmount: amount,
          quantityUnit: unit,
          notes: trimmedNotes.isEmpty ? null : trimmedNotes,
          loggedAt: state.loggedAt,
        );
      }
    }

    state = state.copyWith(
      isSaving: false,
      isDirty: result.isFailure ? state.isDirty : false,
    );
    return result;
  }

  /// Saves the current meal inputs as a reusable custom food in My Foods.
  Future<Result<String>> saveAsCustomFood() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(AuthException('Please sign in to save custom food.'));
    }

    final defaultAmount = state.parsedAmount ?? 100.0;
    final unit = state.parsedAmount != null
        ? state.quantityUnit
        : MealQuantityUnit.serving;

    double calPer100;
    double pPer100;
    double cPer100;
    double fPer100;

    if (state.entryMode == MealNutritionEntryMode.per100) {
      calPer100 = double.tryParse(state.per100CaloriesText.trim()) ?? 0;
      pPer100 = double.tryParse(state.per100ProteinText.trim()) ?? 0;
      cPer100 = double.tryParse(state.per100CarbsText.trim()) ?? 0;
      fPer100 = double.tryParse(state.per100FatText.trim()) ?? 0;
    } else {
      final totalCal = double.tryParse(state.caloriesText.trim()) ?? 0;
      final totalP = double.tryParse(state.proteinText.trim()) ?? 0;
      final totalC = double.tryParse(state.carbsText.trim()) ?? 0;
      final totalF = double.tryParse(state.fatText.trim()) ?? 0;
      if (unit == MealQuantityUnit.serving) {
        final factor = defaultAmount > 0 ? defaultAmount : 1.0;
        calPer100 = totalCal / factor;
        pPer100 = totalP / factor;
        cPer100 = totalC / factor;
        fPer100 = totalF / factor;
      } else {
        final factor = defaultAmount > 0 ? (100.0 / defaultAmount) : 1.0;
        calPer100 = totalCal * factor;
        pPer100 = totalP * factor;
        cPer100 = totalC * factor;
        fPer100 = totalF * factor;
      }
    }

    return ref.read(customFoodRepositoryProvider).addCustomFood(
          userId: userId,
          name: state.name,
          caloriesPer100: double.parse(calPer100.toStringAsFixed(1)),
          proteinPer100: double.parse(pPer100.toStringAsFixed(1)),
          carbsPer100: double.parse(cPer100.toStringAsFixed(1)),
          fatPer100: double.parse(fPer100.toStringAsFixed(1)),
          defaultAmount: defaultAmount,
          unit: unit,
        );
  }

  Future<Result<void>> delete() async {
    final id = args.mealId;
    if (id == null) return const Success(null);

    state = state.copyWith(isDeleting: true);
    final result = args.isPlanMode
        ? await ref.read(plannedMealRepositoryProvider).deletePlannedMeal(id)
        : await ref.read(mealRepositoryProvider).deleteMeal(id);
    state = state.copyWith(
      isDeleting: false,
      isDirty: result.isFailure ? state.isDirty : false,
    );
    return result;
  }
}

final mealFormProvider = NotifierProvider.autoDispose
    .family<MealFormNotifier, MealFormState, MealFormArgs>(
  MealFormNotifier.new,
);
