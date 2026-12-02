import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/quick_add_foods.dart';
import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../providers/app_providers.dart';

@immutable
class MealFormArgs {
  const MealFormArgs({
    this.mealId,
    this.initialDate,
  });

  final String? mealId;
  final DateTime? initialDate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MealFormArgs &&
          runtimeType == other.runtimeType &&
          mealId == other.mealId &&
          initialDate == other.initialDate;

  @override
  int get hashCode => Object.hash(mealId, initialDate);
}

/// Immutable form state for adding or editing a meal.
class MealFormState {
  const MealFormState({
    this.mealId,
    this.existingMeal,
    this.isLoading = false,
    this.isSaving = false,
    this.isDeleting = false,
    this.isDirty = false,
    this.name = '',
    required this.mealType,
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
  final bool isLoading;
  final bool isSaving;
  final bool isDeleting;
  final bool isDirty;
  final String name;
  final MealType mealType;
  final String caloriesText;
  final String proteinText;
  final String carbsText;
  final String fatText;
  final String notes;
  final DateTime loggedAt;
  final String? loadError;

  bool get isEditMode => mealId != null;

  MealFormState copyWith({
    Meal? existingMeal,
    bool? isLoading,
    bool? isSaving,
    bool? isDeleting,
    bool? isDirty,
    String? name,
    MealType? mealType,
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
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isDeleting: isDeleting ?? this.isDeleting,
      isDirty: isDirty ?? this.isDirty,
      name: name ?? this.name,
      mealType: mealType ?? this.mealType,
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

/// ViewModel managing add/edit meal state, quick-add presets, and Drift writes.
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
    final safeLoggedAt = initialLoggedAt.isAfter(now) ? now : initialLoggedAt;

    final initial = MealFormState(
      mealId: args.mealId,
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
    return value == value.roundToDouble()
        ? '${value.toInt()}'
        : value.toStringAsFixed(1);
  }

  void setName(String value) => state = state.copyWith(name: value, isDirty: true);

  void setMealType(MealType type) =>
      state = state.copyWith(mealType: type, isDirty: true);

  void setCaloriesText(String value) =>
      state = state.copyWith(caloriesText: value, isDirty: true);

  void setProteinText(String value) =>
      state = state.copyWith(proteinText: value, isDirty: true);

  void setCarbsText(String value) =>
      state = state.copyWith(carbsText: value, isDirty: true);

  void setFatText(String value) =>
      state = state.copyWith(fatText: value, isDirty: true);

  void setNotes(String value) =>
      state = state.copyWith(notes: value, isDirty: true);

  void setLoggedAt(DateTime value) =>
      state = state.copyWith(loggedAt: value, isDirty: true);

  void applyQuickAdd(QuickAddFood food) {
    state = state.copyWith(
      name: food.name,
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

    state = state.copyWith(isSaving: true);
    final repo = ref.read(mealRepositoryProvider);

    final Result<String> result;
    if (state.existingMeal != null) {
      final updateResult = await repo.updateMeal(
        existing: state.existingMeal!,
        name: state.name,
        mealType: state.mealType,
        calories: calories,
        proteinG: protein,
        carbsG: carbs,
        fatG: fat,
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
        notes: trimmedNotes.isEmpty ? null : trimmedNotes,
        loggedAt: state.loggedAt,
      );
    }

    state = state.copyWith(
      isSaving: false,
      isDirty: result.isFailure ? state.isDirty : false,
    );
    return result;
  }

  Future<Result<void>> delete() async {
    final id = args.mealId;
    if (id == null) return const Success(null);

    state = state.copyWith(isDeleting: true);
    final result = await ref.read(mealRepositoryProvider).deleteMeal(id);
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
