import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../local/app_database.dart';

/// Serialization mapper between Drift [Workout] rows and Firestore documents.
class WorkoutModel {
  const WorkoutModel._();

  static Map<String, dynamic> toFirestore(Workout workout) {
    return {
      'id': workout.id,
      'userId': workout.userId,
      'title': workout.title,
      'category': workout.category,
      'durationMinutes': workout.durationMinutes,
      'caloriesBurned': workout.caloriesBurned,
      'performedAt': Timestamp.fromDate(workout.performedAt.toUtc()),
      'notes': workout.notes,
      'createdAt': Timestamp.fromDate(workout.createdAt.toUtc()),
      'updatedAt': Timestamp.fromDate(workout.updatedAt.toUtc()),
      'isDeleted': workout.isDeleted,
    };
  }

  static WorkoutsCompanion fromFirestore(Map<String, dynamic> data) {
    return WorkoutsCompanion.insert(
      id: data['id'] as String,
      userId: data['userId'] as String,
      title: data['title'] as String,
      category: data['category'] as String,
      durationMinutes: (data['durationMinutes'] as num).toInt(),
      caloriesBurned: (data['caloriesBurned'] as num).toInt(),
      performedAt: _parseTimestamp(data['performedAt']),
      notes: ValueOrNull.of(data['notes'] as String?),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
      isDeleted: Value((data['isDeleted'] as bool?) ?? false),
      syncStatus: const Value('synced'),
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
