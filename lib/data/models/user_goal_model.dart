import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [UserGoal].
class UserGoalModel {
  const UserGoalModel({
    required this.id,
    required this.userId,
    required this.calorieGoal,
    required this.waterGoal,
    required this.sleepGoal,
    this.bodyWeightKg,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final int calorieGoal;
  final int waterGoal;
  final double sleepGoal;
  final double? bodyWeightKg;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory UserGoalModel.fromDrift(UserGoal row) {
    return UserGoalModel(
      id: row.id,
      userId: row.userId,
      calorieGoal: row.calorieGoal,
      waterGoal: row.waterGoal,
      sleepGoal: row.sleepGoal,
      bodyWeightKg: row.bodyWeightKg,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory UserGoalModel.fromMap(Map<String, dynamic> map) {
    return UserGoalModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      calorieGoal: FirestoreMapperUtils.parseInt(
        map['calorieGoal'],
        fallback: 2200,
      ),
      waterGoal: FirestoreMapperUtils.parseInt(
        map['waterGoal'],
        fallback: 8,
      ),
      sleepGoal: FirestoreMapperUtils.parseDouble(
        map['sleepGoal'],
        fallback: 8.0,
      ),
      bodyWeightKg:
          FirestoreMapperUtils.parseNullableDouble(map['bodyWeightKg']),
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
      'calorieGoal': calorieGoal,
      'waterGoal': waterGoal,
      'sleepGoal': sleepGoal,
      if (bodyWeightKg != null) 'bodyWeightKg': bodyWeightKg,
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  UserGoalsCompanion toDrift() {
    return UserGoalsCompanion.insert(
      id: id,
      userId: userId,
      calorieGoal: calorieGoal,
      waterGoal: waterGoal,
      sleepGoal: sleepGoal,
      bodyWeightKg: FirestoreMapperUtils.nullableValue(bodyWeightKg),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
