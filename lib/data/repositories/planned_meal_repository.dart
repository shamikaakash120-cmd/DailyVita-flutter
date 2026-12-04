import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/utils/date_utils.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../local/app_database.dart';
import '../local/daos/meals_dao.dart';
import '../local/daos/planned_meals_dao.dart';
import '../local/tables.dart';
import 'repository_helpers.dart';

/// Result returned when logging a planned meal so callers can offer Undo.
class LogPlannedMealResult {
  const LogPlannedMealResult({
    required this.plannedMealId,
    required this.loggedMealId,
  });

  final String plannedMealId;
  final String loggedMealId;
}

/// Offline-first repository for planned meals, day copying, and one-tap logging.
class PlannedMealRepository {
  PlannedMealRepository(
    this._db,
    this._plannedDao,
    this._mealsDao, {
    Uuid? uuid,
    this._onSyncRequested,
  }) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final PlannedMealsDao _plannedDao;
  final MealsDao _mealsDao;
  final Uuid _uuid;
  final Future<void> Function()? _onSyncRequested;
  final Set<String> _inFlightLogIds = <String>{};

  Stream<List<PlannedMeal>> watchPlannedMealsForDay(
    String userId,
    DateTime day,
  ) {
    return _plannedDao.watchPlannedMealsInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<List<PlannedMeal>> getPlannedMealsForDay(
    String userId,
    DateTime day,
  ) {
    return _plannedDao.getPlannedMealsInRange(
      userId,
      AppDateUtils.startOfDay(day),
      AppDateUtils.endOfDay(day),
    );
  }

  Future<PlannedMeal?> getById(String id) => _plannedDao.getById(id);

  String? _validate({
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
    if (calories < 0 || calories > 5000) {
      return 'Calories must be between 0 and 5000 kcal';
    }
    if (proteinG < 0 || carbsG < 0 || fatG < 0) {
      return 'Macros cannot be negative';
    }
    if (quantityAmount != null &&
        (quantityAmount <= 0 || quantityAmount > 5000)) {
      return 'Enter an amount above 0 and at most 5000';
    }
    return null;
  }

  Future<Result<String>> addPlannedMeal({
    required String userId,
    required DateTime plannedDate,
    required MealType mealType,
    required String name,
    required int calories,
    double proteinG = 0.0,
    double carbsG = 0.0,
    double fatG = 0.0,
    double? quantityAmount,
    MealQuantityUnit? quantityUnit,
  }) async {
    final error = _validate(
      name: name,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      quantityAmount: quantityAmount,
    );
    if (error != null) {
      return Failure(ValidationException(error));
    }

    final resolvedUnit = quantityAmount != null
        ? (quantityUnit ?? MealQuantityUnit.g)
        : null;
    final id = _uuid.v4();
    final now = DateTime.now();
    final normalizedDate = AppDateUtils.startOfDay(plannedDate);

    return guardLocalWrite(
      write: () async {
        await _plannedDao.insertPlannedMeal(
          PlannedMealsCompanion.insert(
            id: id,
            userId: userId,
            plannedDate: normalizedDate,
            mealType: mealType,
            name: name.trim(),
            quantityAmount: Value(quantityAmount),
            quantityUnit: Value(resolvedUnit),
            calories: calories,
            proteinG: Value(proteinG),
            carbsG: Value(carbsG),
            fatG: Value(fatG),
            status: const Value(PlannedMealStatus.planned),
            createdAt: now,
            updatedAt: now,
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        return id;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to save planned meal locally.',
    );
  }

  Future<Result<void>> updatePlannedMeal({
    required PlannedMeal existing,
    required DateTime plannedDate,
    required MealType mealType,
    required String name,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    double? quantityAmount,
    MealQuantityUnit? quantityUnit,
  }) async {
    final error = _validate(
      name: name,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      quantityAmount: quantityAmount,
    );
    if (error != null) {
      return Failure(ValidationException(error));
    }

    final resolvedUnit = quantityAmount != null
        ? (quantityUnit ?? MealQuantityUnit.g)
        : null;

    return guardLocalWrite(
      write: () => _plannedDao.updatePlannedMeal(
        PlannedMealsCompanion(
          id: Value(existing.id),
          userId: Value(existing.userId),
          plannedDate: Value(AppDateUtils.startOfDay(plannedDate)),
          mealType: Value(mealType),
          name: Value(name.trim()),
          quantityAmount: Value(quantityAmount),
          quantityUnit: Value(resolvedUnit),
          calories: Value(calories),
          proteinG: Value(proteinG),
          carbsG: Value(carbsG),
          fatG: Value(fatG),
          status: Value(existing.status),
          loggedMealId: Value(existing.loggedMealId),
          createdAt: Value(existing.createdAt),
          updatedAt: Value(DateTime.now()),
          isDeleted: Value(existing.isDeleted),
          syncStatus: const Value(SyncStatus.pending),
        ),
      ),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to update planned meal locally.',
    );
  }

  Future<Result<void>> deletePlannedMeal(String id) {
    return guardLocalWrite(
      write: () => _plannedDao.softDeletePlannedMeal(id),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to delete planned meal locally.',
    );
  }

  Future<Result<void>> restorePlannedMeal(String id) {
    return guardLocalWrite(
      write: () => _plannedDao.restorePlannedMeal(id),
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to restore planned meal locally.',
    );
  }

  /// Logs [plannedMeal] as a real [Meal] using [loggedAt] (defaults to now)
  /// and marks the plan item as [PlannedMealStatus.logged] in one transaction.
  Future<Result<LogPlannedMealResult>> logPlannedMeal(
    PlannedMeal plannedMeal, {
    DateTime? loggedAt,
  }) async {
    if (_inFlightLogIds.contains(plannedMeal.id)) {
      return const Failure(
        ValidationFailure('Logging is already in progress.'),
      );
    }
    if (plannedMeal.status == PlannedMealStatus.logged &&
        plannedMeal.loggedMealId != null) {
      return const Failure(
        ValidationFailure('This planned meal is already logged.'),
      );
    }

    _inFlightLogIds.add(plannedMeal.id);
    final mealId = _uuid.v4();
    final now = loggedAt ?? DateTime.now();

    try {
      return await guardLocalWrite(
        write: () async {
          await _db.transaction(() async {
            await _mealsDao.insertMeal(
              MealsCompanion.insert(
                id: mealId,
                userId: plannedMeal.userId,
                name: plannedMeal.name,
                mealType: plannedMeal.mealType,
                calories: plannedMeal.calories < 1 ? 1 : plannedMeal.calories,
                proteinG: Value(plannedMeal.proteinG),
                carbsG: Value(plannedMeal.carbsG),
                fatG: Value(plannedMeal.fatG),
                quantityAmount: Value(plannedMeal.quantityAmount),
                quantityUnit: Value(plannedMeal.quantityUnit),
                loggedAt: now,
                createdAt: now,
                updatedAt: now,
                syncStatus: const Value(SyncStatus.pending),
              ),
            );

            await _plannedDao.updatePlannedMeal(
              PlannedMealsCompanion(
                id: Value(plannedMeal.id),
                userId: Value(plannedMeal.userId),
                plannedDate: Value(plannedMeal.plannedDate),
                mealType: Value(plannedMeal.mealType),
                name: Value(plannedMeal.name),
                quantityAmount: Value(plannedMeal.quantityAmount),
                quantityUnit: Value(plannedMeal.quantityUnit),
                calories: Value(plannedMeal.calories),
                proteinG: Value(plannedMeal.proteinG),
                carbsG: Value(plannedMeal.carbsG),
                fatG: Value(plannedMeal.fatG),
                status: const Value(PlannedMealStatus.logged),
                loggedMealId: Value(mealId),
                createdAt: Value(plannedMeal.createdAt),
                updatedAt: Value(now),
                isDeleted: Value(plannedMeal.isDeleted),
                syncStatus: const Value(SyncStatus.pending),
              ),
            );
          });
          return LogPlannedMealResult(
            plannedMealId: plannedMeal.id,
            loggedMealId: mealId,
          );
        },
        onSyncTrigger: _onSyncRequested,
        errorMessage: 'Unable to log planned meal locally.',
      );
    } finally {
      _inFlightLogIds.remove(plannedMeal.id);
    }
  }

  /// Reverts a one-tap log: soft-deletes the created [Meal] and resets the
  /// [PlannedMeal] back to [PlannedMealStatus.planned] in one transaction.
  Future<Result<void>> undoLogPlannedMeal(LogPlannedMealResult result) async {
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        await _db.transaction(() async {
          await _mealsDao.softDeleteMeal(result.loggedMealId, deletedAt: now);
          final existing = await _plannedDao.getById(result.plannedMealId);
          if (existing != null) {
            await _plannedDao.updatePlannedMeal(
              PlannedMealsCompanion(
                id: Value(existing.id),
                userId: Value(existing.userId),
                plannedDate: Value(existing.plannedDate),
                mealType: Value(existing.mealType),
                name: Value(existing.name),
                quantityAmount: Value(existing.quantityAmount),
                quantityUnit: Value(existing.quantityUnit),
                calories: Value(existing.calories),
                proteinG: Value(existing.proteinG),
                carbsG: Value(existing.carbsG),
                fatG: Value(existing.fatG),
                status: const Value(PlannedMealStatus.planned),
                loggedMealId: const Value(null),
                createdAt: Value(existing.createdAt),
                updatedAt: Value(now),
                isDeleted: Value(existing.isDeleted),
                syncStatus: const Value(SyncStatus.pending),
              ),
            );
          }
        });
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to undo logged planned meal.',
    );
  }

  /// Copies all active planned meals from [sourceDay] to each day in [targetDays].
  Future<Result<int>> copyDayPlan({
    required String userId,
    required DateTime sourceDay,
    required List<DateTime> targetDays,
  }) async {
    final sourceMeals = await getPlannedMealsForDay(userId, sourceDay);
    if (sourceMeals.isEmpty) {
      return Failure(
        const ValidationException('No planned meals on this day to copy.'),
      );
    }

    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        var count = 0;
        await _db.transaction(() async {
          for (final targetDay in targetDays) {
            final normalizedTarget = AppDateUtils.startOfDay(targetDay);
            for (final meal in sourceMeals) {
              await _plannedDao.insertPlannedMeal(
                PlannedMealsCompanion.insert(
                  id: _uuid.v4(),
                  userId: userId,
                  plannedDate: normalizedTarget,
                  mealType: meal.mealType,
                  name: meal.name,
                  quantityAmount: Value(meal.quantityAmount),
                  quantityUnit: Value(meal.quantityUnit),
                  calories: meal.calories,
                  proteinG: Value(meal.proteinG),
                  carbsG: Value(meal.carbsG),
                  fatG: Value(meal.fatG),
                  status: const Value(PlannedMealStatus.planned),
                  createdAt: now,
                  updatedAt: now,
                  syncStatus: const Value(SyncStatus.pending),
                ),
              );
              count++;
            }
          }
        });
        return count;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to copy day plan locally.',
    );
  }

  /// Fills [targetDay] with planned meals copied from [sourceMeals] (e.g. yesterday's logged meals).
  Future<Result<int>> planFromMeals({
    required String userId,
    required DateTime targetDay,
    required List<Meal> sourceMeals,
  }) async {
    if (sourceMeals.isEmpty) {
      return Failure(
        const ValidationException('No meals found to plan from.'),
      );
    }

    final normalizedTarget = AppDateUtils.startOfDay(targetDay);
    final now = DateTime.now();
    return guardLocalWrite(
      write: () async {
        var count = 0;
        await _db.transaction(() async {
          for (final meal in sourceMeals) {
            await _plannedDao.insertPlannedMeal(
              PlannedMealsCompanion.insert(
                id: _uuid.v4(),
                userId: userId,
                plannedDate: normalizedTarget,
                mealType: meal.mealType,
                name: meal.name,
                quantityAmount: Value(meal.quantityAmount),
                quantityUnit: Value(meal.quantityUnit),
                calories: meal.calories,
                proteinG: Value(meal.proteinG),
                carbsG: Value(meal.carbsG),
                fatG: Value(meal.fatG),
                status: const Value(PlannedMealStatus.planned),
                createdAt: now,
                updatedAt: now,
                syncStatus: const Value(SyncStatus.pending),
              ),
            );
            count++;
          }
        });
        return count;
      },
      onSyncTrigger: _onSyncRequested,
      errorMessage: 'Unable to plan from meals locally.',
    );
  }
}
