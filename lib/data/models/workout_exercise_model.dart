import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../../domain/exercise_type.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [WorkoutExercise].
class WorkoutExerciseModel {
  const WorkoutExerciseModel({
    required this.id,
    required this.userId,
    required this.workoutId,
    required this.name,
    this.exerciseType = ExerciseType.strength,
    this.sets = 0,
    this.reps = 0,
    this.weightKg = 0.0,
    this.distanceKm,
    this.durationMin,
    this.holdSeconds,
    this.addedWeightKg,
    this.orderIndex = 0,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String workoutId;
  final String name;
  final ExerciseType exerciseType;
  final int sets;
  final int reps;
  final double weightKg;
  final double? distanceKm;
  final double? durationMin;
  final int? holdSeconds;
  final double? addedWeightKg;
  final int orderIndex;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory WorkoutExerciseModel.fromDrift(WorkoutExercise row) {
    return WorkoutExerciseModel(
      id: row.id,
      userId: row.userId,
      workoutId: row.workoutId,
      name: row.name,
      exerciseType: row.exerciseType,
      sets: row.sets,
      reps: row.reps,
      weightKg: row.weightKg,
      distanceKm: row.distanceKm,
      durationMin: row.durationMin,
      holdSeconds: row.holdSeconds,
      addedWeightKg: row.addedWeightKg,
      orderIndex: row.orderIndex,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory WorkoutExerciseModel.fromMap(Map<String, dynamic> map) {
    return WorkoutExerciseModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      workoutId: FirestoreMapperUtils.parseString(map['workoutId']),
      name: FirestoreMapperUtils.parseString(map['name']),
      exerciseType: FirestoreMapperUtils.parseEnum(
        map['exerciseType'],
        ExerciseType.values,
        ExerciseType.strength,
      ),
      sets: FirestoreMapperUtils.parseInt(map['sets']),
      reps: FirestoreMapperUtils.parseInt(map['reps']),
      weightKg: FirestoreMapperUtils.parseDouble(map['weightKg']),
      distanceKm: FirestoreMapperUtils.parseNullableDouble(map['distanceKm']),
      durationMin: FirestoreMapperUtils.parseNullableDouble(map['durationMin']),
      holdSeconds: FirestoreMapperUtils.parseNullableInt(map['holdSeconds']),
      addedWeightKg:
          FirestoreMapperUtils.parseNullableDouble(map['addedWeightKg']),
      orderIndex: FirestoreMapperUtils.parseInt(map['orderIndex']),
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
      'workoutId': workoutId,
      'name': name,
      'exerciseType': exerciseType.name,
      'sets': sets,
      'reps': reps,
      'weightKg': weightKg,
      if (distanceKm != null) 'distanceKm': distanceKm,
      if (durationMin != null) 'durationMin': durationMin,
      if (holdSeconds != null) 'holdSeconds': holdSeconds,
      if (addedWeightKg != null) 'addedWeightKg': addedWeightKg,
      'orderIndex': orderIndex,
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  WorkoutExercisesCompanion toDrift() {
    return WorkoutExercisesCompanion.insert(
      id: id,
      userId: userId,
      workoutId: workoutId,
      name: name,
      exerciseType: Value(exerciseType),
      sets: Value(sets),
      reps: Value(reps),
      weightKg: Value(weightKg),
      distanceKm: FirestoreMapperUtils.nullableValue(distanceKm),
      durationMin: FirestoreMapperUtils.nullableValue(durationMin),
      holdSeconds: FirestoreMapperUtils.nullableValue(holdSeconds),
      addedWeightKg: FirestoreMapperUtils.nullableValue(addedWeightKg),
      orderIndex: Value(orderIndex),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
