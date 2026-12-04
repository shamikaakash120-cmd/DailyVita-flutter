import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [WeeklyPlan].
class WeeklyPlanModel {
  const WeeklyPlanModel({
    required this.id,
    required this.userId,
    required this.dayOfWeek,
    this.routineId,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final int dayOfWeek;
  final String? routineId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory WeeklyPlanModel.fromDrift(WeeklyPlan row) {
    return WeeklyPlanModel(
      id: row.id,
      userId: row.userId,
      dayOfWeek: row.dayOfWeek,
      routineId: row.routineId,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory WeeklyPlanModel.fromMap(Map<String, dynamic> map) {
    return WeeklyPlanModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      dayOfWeek: FirestoreMapperUtils.parseInt(map['dayOfWeek'], fallback: 1),
      routineId: FirestoreMapperUtils.parseNullableString(map['routineId']),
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
      'dayOfWeek': dayOfWeek,
      'routineId': routineId,
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  WeeklyPlansCompanion toDrift() {
    return WeeklyPlansCompanion.insert(
      id: id,
      userId: userId,
      dayOfWeek: dayOfWeek,
      routineId: FirestoreMapperUtils.nullableValue(routineId),
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
