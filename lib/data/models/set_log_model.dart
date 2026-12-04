import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [SetLog].
class SetLogModel {
  const SetLogModel({
    required this.id,
    required this.userId,
    required this.workoutId,
    required this.exerciseId,
    required this.setIndex,
    this.reps,
    this.weightKg,
    this.durationSec,
    this.distanceKm,
    this.isPersonalBest = false,
    required this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String workoutId;
  final String exerciseId;
  final int setIndex;
  final int? reps;
  final double? weightKg;
  final int? durationSec;
  final double? distanceKm;
  final bool isPersonalBest;
  final DateTime completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory SetLogModel.fromDrift(SetLog row) {
    return SetLogModel(
      id: row.id,
      userId: row.userId,
      workoutId: row.workoutId,
      exerciseId: row.exerciseId,
      setIndex: row.setIndex,
      reps: row.reps,
      weightKg: row.weightKg,
      durationSec: row.durationSec,
      distanceKm: row.distanceKm,
      isPersonalBest: row.isPersonalBest,
      completedAt: row.completedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory SetLogModel.fromMap(Map<String, dynamic> map) {
    return SetLogModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      workoutId: FirestoreMapperUtils.parseString(map['workoutId']),
      exerciseId: FirestoreMapperUtils.parseString(map['exerciseId']),
      setIndex: FirestoreMapperUtils.parseInt(map['setIndex']),
      reps: FirestoreMapperUtils.parseNullableInt(map['reps']),
      weightKg: FirestoreMapperUtils.parseNullableDouble(map['weightKg']),
      durationSec: FirestoreMapperUtils.parseNullableInt(map['durationSec']),
      distanceKm: FirestoreMapperUtils.parseNullableDouble(map['distanceKm']),
      isPersonalBest: FirestoreMapperUtils.parseBool(map['isPersonalBest']),
      completedAt: FirestoreMapperUtils.parseTimestamp(map['completedAt']),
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
      'exerciseId': exerciseId,
      'setIndex': setIndex,
      if (reps != null) 'reps': reps,
      if (weightKg != null) 'weightKg': weightKg,
      if (durationSec != null) 'durationSec': durationSec,
      if (distanceKm != null) 'distanceKm': distanceKm,
      'isPersonalBest': isPersonalBest,
      'completedAt': FirestoreMapperUtils.toTimestamp(completedAt),
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  SetLogsCompanion toDrift() {
    return SetLogsCompanion.insert(
      id: id,
      userId: userId,
      workoutId: workoutId,
      exerciseId: exerciseId,
      setIndex: setIndex,
      reps: FirestoreMapperUtils.nullableValue(reps),
      weightKg: FirestoreMapperUtils.nullableValue(weightKg),
      durationSec: FirestoreMapperUtils.nullableValue(durationSec),
      distanceKm: FirestoreMapperUtils.nullableValue(distanceKm),
      isPersonalBest: Value(isPersonalBest),
      completedAt: completedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
