import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [BodyMetric].
class BodyMetricModel {
  const BodyMetricModel({
    required this.id,
    required this.userId,
    required this.weightKg,
    required this.loggedAt,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final double weightKg;
  final DateTime loggedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory BodyMetricModel.fromDrift(BodyMetric row) {
    return BodyMetricModel(
      id: row.id,
      userId: row.userId,
      weightKg: row.weightKg,
      loggedAt: row.loggedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory BodyMetricModel.fromMap(Map<String, dynamic> map) {
    return BodyMetricModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      weightKg: FirestoreMapperUtils.parseDouble(map['weightKg'], fallback: 70.0),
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
      'weightKg': weightKg,
      'loggedAt': FirestoreMapperUtils.toTimestamp(loggedAt),
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  BodyMetricsCompanion toDrift() {
    return BodyMetricsCompanion.insert(
      id: id,
      userId: userId,
      weightKg: weightKg,
      loggedAt: loggedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
