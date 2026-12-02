import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [WorkoutExercise].
class WorkoutExerciseModel {
  const WorkoutExerciseModel({
    required this.id,
    required this.userId,
    required this.workoutId,
    required this.name,
    required this.sets,
    required this.reps,
    this.weightKg = 0.0,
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
  final int sets;
  final int reps;
  final double weightKg;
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
      sets: row.sets,
      reps: row.reps,
      weightKg: row.weightKg,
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
      sets: FirestoreMapperUtils.parseInt(map['sets']),
      reps: FirestoreMapperUtils.parseInt(map['reps']),
      weightKg: FirestoreMapperUtils.parseDouble(map['weightKg']),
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
      'sets': sets,
      'reps': reps,
      'weightKg': weightKg,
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
      sets: sets,
      reps: reps,
      weightKg: Value(weightKg),
      orderIndex: Value(orderIndex),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
