import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../../domain/goal_calculator.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [UserGoal] (includes [UserProfile] fields).
class UserGoalModel {
  const UserGoalModel({
    required this.id,
    required this.userId,
    required this.calorieGoal,
    required this.waterGoal,
    required this.sleepGoal,
    this.bodyWeightKg,
    this.proteinGoalG,
    this.carbsGoalG,
    this.fatGoalG,
    this.sex,
    this.birthYear,
    this.heightCm,
    this.activityLevel,
    this.goalType,
    this.onboardingDone = false,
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
  final int? proteinGoalG;
  final int? carbsGoalG;
  final int? fatGoalG;
  final UserSex? sex;
  final int? birthYear;
  final double? heightCm;
  final ActivityLevel? activityLevel;
  final GoalType? goalType;
  final bool onboardingDone;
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
      proteinGoalG: row.proteinGoalG,
      carbsGoalG: row.carbsGoalG,
      fatGoalG: row.fatGoalG,
      sex: row.sex,
      birthYear: row.birthYear,
      heightCm: row.heightCm,
      activityLevel: row.activityLevel,
      goalType: row.goalType,
      onboardingDone: row.onboardingDone,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory UserGoalModel.fromMap(Map<String, dynamic> map) {
    final rawSex = FirestoreMapperUtils.parseNullableString(map['sex']);
    final rawActivity = FirestoreMapperUtils.parseNullableString(
      map['activityLevel'],
    );
    final rawGoalType = FirestoreMapperUtils.parseNullableString(
      map['goalType'],
    );

    return UserGoalModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      calorieGoal: FirestoreMapperUtils.parseInt(
        map['calorieGoal'],
        fallback: 2200,
      ),
      waterGoal: FirestoreMapperUtils.parseInt(map['waterGoal'], fallback: 8),
      sleepGoal: FirestoreMapperUtils.parseDouble(
        map['sleepGoal'],
        fallback: 8.0,
      ),
      bodyWeightKg: FirestoreMapperUtils.parseNullableDouble(
        map['bodyWeightKg'],
      ),
      proteinGoalG: FirestoreMapperUtils.parseNullableInt(map['proteinGoalG']),
      carbsGoalG: FirestoreMapperUtils.parseNullableInt(map['carbsGoalG']),
      fatGoalG: FirestoreMapperUtils.parseNullableInt(map['fatGoalG']),
      sex: rawSex != null
          ? FirestoreMapperUtils.parseEnum(
              rawSex,
              UserSex.values,
              UserSex.other,
            )
          : null,
      birthYear: FirestoreMapperUtils.parseNullableInt(map['birthYear']),
      heightCm: FirestoreMapperUtils.parseNullableDouble(map['heightCm']),
      activityLevel: rawActivity != null
          ? FirestoreMapperUtils.parseEnum(
              rawActivity,
              ActivityLevel.values,
              ActivityLevel.moderate,
            )
          : null,
      goalType: rawGoalType != null
          ? FirestoreMapperUtils.parseEnum(
              rawGoalType,
              GoalType.values,
              GoalType.maintain,
            )
          : null,
      onboardingDone: FirestoreMapperUtils.parseBool(map['onboardingDone']),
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
      if (proteinGoalG != null) 'proteinGoalG': proteinGoalG,
      if (carbsGoalG != null) 'carbsGoalG': carbsGoalG,
      if (fatGoalG != null) 'fatGoalG': fatGoalG,
      if (sex != null) 'sex': sex!.name,
      if (birthYear != null) 'birthYear': birthYear,
      if (heightCm != null) 'heightCm': heightCm,
      if (activityLevel != null) 'activityLevel': activityLevel!.name,
      if (goalType != null) 'goalType': goalType!.name,
      'onboardingDone': onboardingDone,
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
      proteinGoalG: FirestoreMapperUtils.nullableValue(proteinGoalG),
      carbsGoalG: FirestoreMapperUtils.nullableValue(carbsGoalG),
      fatGoalG: FirestoreMapperUtils.nullableValue(fatGoalG),
      sex: FirestoreMapperUtils.nullableValue(sex),
      birthYear: FirestoreMapperUtils.nullableValue(birthYear),
      heightCm: FirestoreMapperUtils.nullableValue(heightCm),
      activityLevel: FirestoreMapperUtils.nullableValue(activityLevel),
      goalType: FirestoreMapperUtils.nullableValue(goalType),
      onboardingDone: Value(onboardingDone),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
