import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../local/app_database.dart';
import '../local/daos/meals_dao.dart';
import '../local/tables.dart';
import 'repository_helpers.dart';

/// Offline-first repository for nutrition and meal logs.
class MealRepository {
  MealRepository(
    this._mealsDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final MealsDao _mealsDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<Meal>> watchMeals(String userId) {
    return _mealsDao.watchActiveMeals(userId);
  }

  Stream<List<Meal>> watchMealsForDay(String userId, DateTime day) {
    return _mealsDao.watchMealsInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<Meal?> getMealById(String mealId) {
    return _mealsDao.getById(mealId);
  }

  Future<Result<String>> addMeal({
    required String userId,
    required String name,
    required MealType mealType,
    required int calories,
    double proteinG = 0.0,
    double carbsG = 0.0,
    double fatG = 0.0,
    double? quantityAmount,
    MealQuantityUnit? quantityUnit,
    String? notes,
    required DateTime loggedAt,
  }) async {
    final validationError = _validateMealInputs(
      name: name,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      quantityAmount: quantityAmount,
    );
    if (validationError != null) {
      return Failure(ValidationException(validationError));
    }

    final resolvedUnit = quantityAmount != null
        ? (quantityUnit ?? MealQuantityUnit.g)
        : null;

    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _mealsDao.insertMeal(
          MealsCompanion.insert(
            id: id,
            userId: userId,
            name: name.trim(),
            mealType: mealType,
            calories: calories,
            proteinG: Value(proteinG),
            carbsG: Value(carbsG),
            fatG: Value(fatG),
            quantityAmount: Value(quantityAmount),
            quantityUnit: Value(resolvedUnit),
            notes: Value(notes?.trim()),
            loggedAt: loggedAt,
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save meal locally.',
    );
  }

  Future<Result<void>> updateMeal({
    required Meal existing,
    required String name,
    required MealType mealType,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    double? quantityAmount,
    MealQuantityUnit? quantityUnit,
    String? notes,
    required DateTime loggedAt,
  }) async {
    final validationError = _validateMealInputs(
      name: name,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      quantityAmount: quantityAmount,
    );
    if (validationError != null) {
      return Failure(ValidationException(validationError));
    }

    final resolvedUnit = quantityAmount != null
        ? (quantityUnit ?? MealQuantityUnit.g)
        : null;

    return guardLocalWrite(
      write: () => _mealsDao.updateMeal(
        MealsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          name: Value(name.trim()),
          mealType: Value(mealType),
          calories: Value(calories),
          proteinG: Value(proteinG),
          carbsG: Value(carbsG),
          fatG: Value(fatG),
          quantityAmount: Value(quantityAmount),
          quantityUnit: Value(resolvedUnit),
          notes: Value(notes?.trim()),
          loggedAt: Value(loggedAt),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update meal locally.',
    );
  }

  String? _validateMealInputs({
    required String name,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required double? quantityAmount,
  }) {
    if (name.trim().length < 2 || name.trim().length > 60) {
      return 'Meal name must be between 2 and 60 characters';
    }
    if (calories < 1 || calories > 5000) {
      return 'Calories must be between 1 and 5000 kcal';
    }
    if (proteinG < 0 || carbsG < 0 || fatG < 0) {
      return 'Macros cannot be negative';
    }
    if (quantityAmount != null &&
        !MealNutritionScaler.isValidAmount(quantityAmount)) {
      return 'Enter an amount between 1 and 5000';
    }
    return null;
  }

  Future<Result<void>> deleteMeal(String mealId) {
    return guardLocalWrite(
      write: () => _mealsDao.softDeleteMeal(mealId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete meal locally.',
    );
  }

  Future<Result<void>> restoreMeal(String mealId) {
    return guardLocalWrite(
      write: () => _mealsDao.restoreMeal(mealId),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore meal locally.',
    );
  }
}
