import 'package:drift/drift.dart';

import '../../core/constants/food_library.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/meal_nutrition_scaler.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [CustomFood].
class CustomFoodModel {
  const CustomFoodModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.caloriesPer100,
    this.proteinPer100 = 0.0,
    this.carbsPer100 = 0.0,
    this.fatPer100 = 0.0,
    required this.defaultAmount,
    this.unit = MealQuantityUnit.g,
    this.isFavorite = false,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String name;
  final double caloriesPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatPer100;
  final double defaultAmount;
  final MealQuantityUnit unit;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory CustomFoodModel.fromDrift(CustomFood row) {
    return CustomFoodModel(
      id: row.id,
      userId: row.userId,
      name: row.name,
      caloriesPer100: row.caloriesPer100,
      proteinPer100: row.proteinPer100,
      carbsPer100: row.carbsPer100,
      fatPer100: row.fatPer100,
      defaultAmount: row.defaultAmount,
      unit: row.unit,
      isFavorite: row.isFavorite,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory CustomFoodModel.fromMap(Map<String, dynamic> map) {
    return CustomFoodModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      name: FirestoreMapperUtils.parseString(map['name']),
      caloriesPer100: FirestoreMapperUtils.parseDouble(map['caloriesPer100']),
      proteinPer100: FirestoreMapperUtils.parseDouble(map['proteinPer100']),
      carbsPer100: FirestoreMapperUtils.parseDouble(map['carbsPer100']),
      fatPer100: FirestoreMapperUtils.parseDouble(map['fatPer100']),
      defaultAmount: FirestoreMapperUtils.parseDouble(
        map['defaultAmount'],
        fallback: 100.0,
      ),
      unit: FirestoreMapperUtils.parseEnum(
        map['unit'],
        MealQuantityUnit.values,
        MealQuantityUnit.g,
      ),
      isFavorite: FirestoreMapperUtils.parseBool(map['isFavorite']),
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
      'caloriesPer100': caloriesPer100,
      'proteinPer100': proteinPer100,
      'carbsPer100': carbsPer100,
      'fatPer100': fatPer100,
      'defaultAmount': defaultAmount,
      'unit': unit.name,
      'isFavorite': isFavorite,
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  CustomFoodsCompanion toDrift() {
    return CustomFoodsCompanion.insert(
      id: id,
      userId: userId,
      name: name,
      caloriesPer100: caloriesPer100,
      proteinPer100: Value(proteinPer100),
      carbsPer100: Value(carbsPer100),
      fatPer100: Value(fatPer100),
      defaultAmount: defaultAmount,
      unit: Value(unit),
      isFavorite: Value(isFavorite),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }

  /// Converts a [CustomFood] row into a [FoodItem] for reuse in [FoodPickerSheet].
  static FoodItem toFoodItem(CustomFood food) {
    return FoodItem(
      id: 'custom:${food.id}',
      name: food.name,
      category: FoodCategory.all,
      defaultAmount: food.defaultAmount,
      defaultUnit: food.unit,
      caloriesPer100: food.caloriesPer100,
      proteinPer100: food.proteinPer100,
      carbsPer100: food.carbsPer100,
      fatPer100: food.fatPer100,
    );
  }
}
