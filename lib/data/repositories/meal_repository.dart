import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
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
    String? notes,
    required DateTime loggedAt,
  }) {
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
    String? notes,
    required DateTime loggedAt,
  }) {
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
