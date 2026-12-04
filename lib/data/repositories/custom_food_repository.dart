import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../local/app_database.dart';
import '../local/daos/custom_foods_dao.dart';
import 'repository_helpers.dart';

/// Offline-first repository for user-defined custom foods & favorites.
class CustomFoodRepository {
  CustomFoodRepository(
    this._dao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final CustomFoodsDao _dao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;

  Stream<List<CustomFood>> watchCustomFoods(String userId) {
    return _dao.watchActiveCustomFoods(userId);
  }

  Future<List<CustomFood>> getCustomFoods(String userId) {
    return _dao.getActiveCustomFoods(userId);
  }

  Future<CustomFood?> getById(String id) => _dao.getById(id);

  static String? validate({
    required String name,
    required double caloriesPer100,
    required double proteinPer100,
    required double carbsPer100,
    required double fatPer100,
    required double defaultAmount,
  }) {
    final trimmed = name.trim();
    if (trimmed.length < 2 || trimmed.length > 60) {
      return 'Food name must be between 2 and 60 characters';
    }
    if (caloriesPer100 < 0 || caloriesPer100 > 1000) {
      return 'Calories per 100 must be between 0 and 1000 kcal';
    }
    if (proteinPer100 < 0 || carbsPer100 < 0 || fatPer100 < 0) {
      return 'Macros cannot be negative';
    }
    if (proteinPer100 > 1000 || carbsPer100 > 1000 || fatPer100 > 1000) {
      return 'Macros per 100 must be at most 1000 g';
    }
    if (defaultAmount <= 0 || defaultAmount > 5000) {
      return 'Default amount must be above 0 and at most 5000';
    }
    return null;
  }

  Future<Result<String>> addCustomFood({
    required String userId,
    required String name,
    required double caloriesPer100,
    double proteinPer100 = 0.0,
    double carbsPer100 = 0.0,
    double fatPer100 = 0.0,
    required double defaultAmount,
    MealQuantityUnit unit = MealQuantityUnit.g,
    bool isFavorite = false,
  }) async {
    final error = validate(
      name: name,
      caloriesPer100: caloriesPer100,
      proteinPer100: proteinPer100,
      carbsPer100: carbsPer100,
      fatPer100: fatPer100,
      defaultAmount: defaultAmount,
    );
    if (error != null) {
      return Failure(ValidationException(error));
    }

    final id = _uuid.v4();
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _dao.insertCustomFood(
          CustomFoodsCompanion.insert(
            id: id,
            userId: userId,
            name: name.trim(),
            caloriesPer100: caloriesPer100,
            proteinPer100: Value(proteinPer100),
            carbsPer100: Value(carbsPer100),
            fatPer100: Value(fatPer100),
            defaultAmount: defaultAmount,
            unit: Value(unit),
            isFavorite: Value(isFavorite),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save custom food locally.',
    );
  }

  Future<Result<void>> updateCustomFood({
    required CustomFood existing,
    required String name,
    required double caloriesPer100,
    required double proteinPer100,
    required double carbsPer100,
    required double fatPer100,
    required double defaultAmount,
    required MealQuantityUnit unit,
    bool? isFavorite,
  }) async {
    final error = validate(
      name: name,
      caloriesPer100: caloriesPer100,
      proteinPer100: proteinPer100,
      carbsPer100: carbsPer100,
      fatPer100: fatPer100,
      defaultAmount: defaultAmount,
    );
    if (error != null) {
      return Failure(ValidationException(error));
    }

    return guardLocalWrite(
      write: () => _dao.updateCustomFood(
        CustomFoodsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          name: Value(name.trim()),
          caloriesPer100: Value(caloriesPer100),
          proteinPer100: Value(proteinPer100),
          carbsPer100: Value(carbsPer100),
          fatPer100: Value(fatPer100),
          defaultAmount: Value(defaultAmount),
          unit: Value(unit),
          isFavorite: Value(isFavorite ?? existing.isFavorite),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update custom food locally.',
    );
  }

  Future<Result<void>> toggleFavorite(CustomFood food) {
    return guardLocalWrite(
      write: () => _dao.updateCustomFood(
        CustomFoodsCompanion(
          id: Value(food.id),
          userId: Value(food.userId),
          name: Value(food.name),
          caloriesPer100: Value(food.caloriesPer100),
          proteinPer100: Value(food.proteinPer100),
          carbsPer100: Value(food.carbsPer100),
          fatPer100: Value(food.fatPer100),
          defaultAmount: Value(food.defaultAmount),
          unit: Value(food.unit),
          isFavorite: Value(!food.isFavorite),
          createdAt: Value(food.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(food.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update favorite status.',
    );
  }

  Future<Result<void>> deleteCustomFood(String id) {
    return guardLocalWrite(
      write: () => _dao.softDeleteCustomFood(id),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete custom food locally.',
    );
  }

  Future<Result<void>> restoreCustomFood(String id) {
    return guardLocalWrite(
      write: () => _dao.restoreCustomFood(id),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore custom food locally.',
    );
  }
}
