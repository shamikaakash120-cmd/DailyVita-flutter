import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import 'firestore_mapper_utils.dart';

/// Firestore <-> Drift mapper model for [MoodEntry].
class MoodEntryModel {
  const MoodEntryModel({
    required this.id,
    required this.userId,
    required this.mood,
    required this.energy,
    this.note,
    required this.loggedAt,
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
    this.syncStatus = SyncStatus.synced,
  });

  final String id;
  final String userId;
  final int mood;
  final int energy;
  final String? note;
  final DateTime loggedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isDeleted;
  final SyncStatus syncStatus;

  factory MoodEntryModel.fromDrift(MoodEntry row) {
    return MoodEntryModel(
      id: row.id,
      userId: row.userId,
      mood: row.mood,
      energy: row.energy,
      note: row.note,
      loggedAt: row.loggedAt,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: row.syncStatus,
    );
  }

  factory MoodEntryModel.fromMap(Map<String, dynamic> map) {
    return MoodEntryModel(
      id: FirestoreMapperUtils.parseString(map['id']),
      userId: FirestoreMapperUtils.parseString(map['userId']),
      mood: FirestoreMapperUtils.parseInt(map['mood'], fallback: 3),
      energy: FirestoreMapperUtils.parseInt(map['energy'], fallback: 3),
      note: FirestoreMapperUtils.parseNullableString(map['note']),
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
      'mood': mood,
      'energy': energy,
      'note': note,
      'loggedAt': FirestoreMapperUtils.toTimestamp(loggedAt),
      'createdAt': FirestoreMapperUtils.toTimestamp(createdAt),
      'updatedAt': FirestoreMapperUtils.toTimestamp(updatedAt),
      'isDeleted': isDeleted,
    };
  }

  MoodEntriesCompanion toDrift() {
    return MoodEntriesCompanion.insert(
      id: id,
      userId: userId,
      mood: mood,
      energy: energy,
      note: FirestoreMapperUtils.nullableValue(note),
      loggedAt: loggedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      isDeleted: Value(isDeleted),
      syncStatus: Value(syncStatus),
    );
  }
}
