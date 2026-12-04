import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/tables.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [Workout].
class WorkoutModel {
  const WorkoutModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.durationMin,
    this.notes,
    required this.performedAt,
    this.isRoutine = false,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final String name;
  final WorkoutType type;
  final int durationMin;
  final String? notes;
  final DateTime performedAt;
  final bool isRoutine;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory WorkoutModel.fromDrift(Workout row) {
    return WorkoutModel(
      id: row.id,
      userId: row.userId,
      name: row.name,
      type: row.type,
      durationMin: row.durationMin,
      notes: row.notes,
      performedAt: row.performedAt,
      isRoutine: row.isRoutine,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory WorkoutModel.fromMap(Map<String, dynamic> map) {
    return WorkoutModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      name: FirestoreMapperUtils.parseString(map['name']),
      type: FirestoreMapperUtils.parseEnum(
        map['type'],
        WorkoutType.values,
        WorkoutType.strength,
      ),
      durationMin: FirestoreMapperUtils.parseInt(map['durationMin']),
      notes: FirestoreMapperUtils.parseNullableString(map['notes']),
      performedAt: FirestoreMapperUtils.parseTimestamp(map['performedAt']),
      isRoutine: FirestoreMapperUtils.parseBool(map['isRoutine']),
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
      'type': type.name,
      'durationMin': durationMin,
      'notes': notes,
      'performedAt': FirestoreMapperUtils.toTimestamp(performedAt),
      'isRoutine': isRoutine,
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  WorkoutsCompanion toDrift() {
    return WorkoutsCompanion.insert(
      id: id,
      userId: userId,
      name: name,
      type: type,
      durationMin: durationMin,
      notes: FirestoreMapperUtils.nullableValue(notes),
      performedAt: performedAt,
      isRoutine: Value(isRoutine),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
