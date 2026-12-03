import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../local/app_database.dart';
import '../local/tables.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [Meal].
class MealModel {
  const MealModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.mealType,
    required this.calories,
    this.proteinG = 0.0,
    this.carbsG = 0.0,
    this.fatG = 0.0,
    this.quantityAmount,
    this.quantityUnit,
    this.notes,
    required this.loggedAt,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String name;
  final MealType mealType;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double? quantityAmount;
  final MealQuantityUnit? quantityUnit;
  final String? notes;
  final DateTime loggedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory MealModel.fromDrift(Meal row) {
    return MealModel(
      id: row.id,
      userId: row.userId,
      name: row.name,
      mealType: row.mealType,
      calories: row.calories,
      proteinG: row.proteinG,
      carbsG: row.carbsG,
      fatG: row.fatG,
      quantityAmount: row.quantityAmount,
      quantityUnit: row.quantityAmount != null
          ? (row.quantityUnit ?? MealQuantityUnit.g)
          : row.quantityUnit,
      notes: row.notes,
      loggedAt: row.loggedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory MealModel.fromMap(Map<String, dynamic> map) {
    final parsedAmount =
        FirestoreMapperUtils.parseNullableDouble(map['quantityAmount']);
    final rawUnit = FirestoreMapperUtils.parseNullableString(map['quantityUnit']);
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

    return MealModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      name: FirestoreMapperUtils.parseString(map['name']),
      mealType: FirestoreMapperUtils.parseEnum(
        map['mealType'],
        MealType.values,
        MealType.snack,
      ),
      calories: FirestoreMapperUtils.parseInt(map['calories']),
      proteinG: FirestoreMapperUtils.parseDouble(map['proteinG']),
      carbsG: FirestoreMapperUtils.parseDouble(map['carbsG']),
      fatG: FirestoreMapperUtils.parseDouble(map['fatG']),
      quantityAmount: parsedAmount,
      quantityUnit: parsedUnit,
      notes: FirestoreMapperUtils.parseNullableString(map['notes']),
      loggedAt: FirestoreMapperUtils.parseTimestamp(map['loggedAt']),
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
      'name': name,
      'mealType': mealType.name,
      'calories': calories,
      'proteinG': proteinG,
      'carbsG': carbsG,
      'fatG': fatG,
      'quantityAmount': quantityAmount,
      'quantityUnit': quantityAmount != null
          ? (quantityUnit ?? MealQuantityUnit.g).name
          : quantityUnit?.name,
      'notes': notes,
      'loggedAt': FirestoreMapperUtils.toTimestamp(loggedAt),
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  MealsCompanion toDrift() {
    return MealsCompanion.insert(
      id: id,
      userId: userId,
      name: name,
      mealType: mealType,
      calories: calories,
      proteinG: Value(proteinG),
      carbsG: Value(carbsG),
      fatG: Value(fatG),
      quantityAmount: FirestoreMapperUtils.nullableValue(quantityAmount),
      quantityUnit: FirestoreMapperUtils.nullableValue(
        quantityAmount != null
            ? (quantityUnit ?? MealQuantityUnit.g)
            : quantityUnit,
      ),
      notes: FirestoreMapperUtils.nullableValue(notes),
      loggedAt: loggedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
