import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../local/app_database.dart';
import '../local/tables.dart';

/// Serialization mapper between Drift [Workout] rows and Firestore documents.
class WorkoutModel {
  const WorkoutModel._();

  static Map<String, dynamic> toFirestore(Workout workout) {
    return {
      'id': workout.id,
      'userId': workout.userId,
      'name': workout.name,
      'type': workout.type.name,
      'durationMin': workout.durationMin,
      'notes': workout.notes,
      'performedAt': Timestamp.fromDate(workout.performedAt.toUtc()),
      'createdAt': Timestamp.fromDate(workout.createdAt.toUtc()),
      'updatedAt': Timestamp.fromDate(workout.updatedAt.toUtc()),
      'isDeleted': workout.isDeleted,
    };
  }

  static WorkoutsCompanion fromFirestore(Map<String, dynamic> data) {
    final rawType = data['type'] as String? ?? WorkoutType.strength.name;
    final parsedType = WorkoutType.values.firstWhere(
      (t) => t.name == rawType,
      orElse: () => WorkoutType.strength,
    );

    return WorkoutsCompanion.insert(
      id: data['id'] as String,
      userId: data['userId'] as String,
      name: data['name'] as String,
      type: parsedType,
      durationMin: (data['durationMin'] as num).toInt(),
      notes: ValueOrNull.of(data['notes'] as String?),
      performedAt: _parseTimestamp(data['performedAt']),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
      isDeleted: Value((data['isDeleted'] as bool?) ?? false),
      syncStatus: const Value(SyncStatus.synced),
    );
  }

  static DateTime _parseTimestamp(Object? raw) {
    if (raw is Timestamp) return raw.toDate().toLocal();
    if (raw is String) return DateTime.parse(raw).toLocal();
    return DateTime.now();
  }
}

/// Small Drift helper to keep nullable [Value] construction concise.
class ValueOrNull {
  const ValueOrNull._();

  static Value<T?> of<T>(T? value) =>
      value == null ? const Value.absent() : Value(value);
}
