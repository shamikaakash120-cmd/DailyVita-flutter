import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../local/app_database.dart';
import '../local/tables.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [PlannedMeal].
class PlannedMealModel {
  const PlannedMealModel({
    required this.id,
    required this.userId,
    required this.plannedDate,
    required this.mealType,
    required this.name,
    this.quantityAmount,
    this.quantityUnit,
    required this.calories,
    this.proteinG = 0.0,
    this.carbsG = 0.0,
    this.fatG = 0.0,
    this.status = PlannedMealStatus.planned,
    this.loggedMealId,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final DateTime plannedDate;
  final MealType mealType;
  final String name;
  final double? quantityAmount;
  final MealQuantityUnit? quantityUnit;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final PlannedMealStatus status;
  final String? loggedMealId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory PlannedMealModel.fromDrift(PlannedMeal row) {
    return PlannedMealModel(
      id: row.id,
      userId: row.userId,
      plannedDate: row.plannedDate,
      mealType: row.mealType,
      name: row.name,
      quantityAmount: row.quantityAmount,
      quantityUnit: row.quantityAmount != null
          ? (row.quantityUnit ?? MealQuantityUnit.g)
          : row.quantityUnit,
      calories: row.calories,
      proteinG: row.proteinG,
      carbsG: row.carbsG,
      fatG: row.fatG,
      status: row.status,
      loggedMealId: row.loggedMealId,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory PlannedMealModel.fromMap(Map<String, dynamic> map) {
    final parsedAmount =
        FirestoreMapperUtils.parseNullableDouble(map['quantityAmount']);
    final rawUnit =
        FirestoreMapperUtils.parseNullableString(map['quantityUnit']);
    MealQuantityUnit? parsedUnit;
    if (rawUnit != null) {
      parsedUnit = FirestoreMapperUtils.parseEnum(
        rawUnit,
        MealQuantityUnit.values,
        MealQuantityUnit.g,
      );
    } else if (parsedAmount != null) {
      parsedUnit = MealQuantityUnit.g;
    }

    return PlannedMealModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      plannedDate: FirestoreMapperUtils.parseTimestamp(map['plannedDate']),
      mealType: FirestoreMapperUtils.parseEnum(
        map['mealType'],
        MealType.values,
        MealType.snack,
      ),
      name: FirestoreMapperUtils.parseString(map['name']),
      quantityAmount: parsedAmount,
      quantityUnit: parsedUnit,
      calories: FirestoreMapperUtils.parseInt(map['calories']),
      proteinG: FirestoreMapperUtils.parseDouble(map['proteinG']),
      carbsG: FirestoreMapperUtils.parseDouble(map['carbsG']),
      fatG: FirestoreMapperUtils.parseDouble(map['fatG']),
      status: FirestoreMapperUtils.parseEnum(
        map['status'],
        PlannedMealStatus.values,
        PlannedMealStatus.planned,
      ),
      loggedMealId:
          FirestoreMapperUtils.parseNullableString(map['loggedMealId']),
      createdAt: FirestoreMapperUtils.parseTimestamp(map['createdAt']),
      updatedAt: FirestoreMapperUtils.parseTimestamp(map['updatedAt']),
      isDeleted: FirestoreMapperUtils.parseBool(map['isDeleted']),
      syncStatus: SyncStatus.synced,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'plannedDate': FirestoreMapperUtils.toTimestamp(plannedDate),
      'mealType': mealType.name,
      'name': name,
      'quantityAmount': quantityAmount,
      'quantityUnit': quantityAmount != null
          ? (quantityUnit ?? MealQuantityUnit.g).name
          : quantityUnit?.name,
      'calories': calories,
      'proteinG': proteinG,
      'carbsG': carbsG,
      'fatG': fatG,
      'status': status.name,
      'loggedMealId': loggedMealId,
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  PlannedMealsCompanion toDrift() {
    return PlannedMealsCompanion.insert(
      id: id,
      userId: userId,
      plannedDate: plannedDate,
      mealType: mealType,
      name: name,
      quantityAmount: FirestoreMapperUtils.nullableValue(quantityAmount),
      quantityUnit: FirestoreMapperUtils.nullableValue(
        quantityAmount != null
            ? (quantityUnit ?? MealQuantityUnit.g)
            : quantityUnit,
      ),
      calories: calories,
      proteinG: Value(proteinG),
      carbsG: Value(carbsG),
      fatG: Value(fatG),
      status: Value(status),
      loggedMealId: FirestoreMapperUtils.nullableValue(loggedMealId),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
