import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/exercise_type.dart';
import '../utils/app_logger.dart';

/// Built-in exercise definition with category and sensible defaults.
class LibraryExercise {
  const LibraryExercise({
    required this.name,
    required this.type,
    required this.category,
    this.defaultSets = 3,
    this.defaultReps = 10,
    this.defaultWeightKg = 0.0,
    this.defaultAddedWeightKg,
    this.defaultDistanceKm,
    this.defaultDurationMin,
    this.defaultHoldSeconds,
  });

  final String name;
  final ExerciseType type;
  final String category;
  final int defaultSets;
  final int defaultReps;
  final double defaultWeightKg;
  final double? defaultAddedWeightKg;
  final double? defaultDistanceKm;
  final double? defaultDurationMin;
  final int? defaultHoldSeconds;
}

/// Curated library of 35 built-in exercises across all 4 [ExerciseType]s.
class ExerciseLibrary {
  const ExerciseLibrary._();

  static const List<LibraryExercise> all = <LibraryExercise>[
    // Strength (10)
    LibraryExercise(
      name: 'Bench Press',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 4,
      defaultReps: 8,
      defaultWeightKg: 60,
    ),
    LibraryExercise(
      name: 'Squat (barbell)',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 4,
      defaultReps: 8,
      defaultWeightKg: 80,
    ),
    LibraryExercise(
      name: 'Deadlift',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 5,
      defaultWeightKg: 100,
    ),
    LibraryExercise(
      name: 'Overhead Press',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 8,
      defaultWeightKg: 40,
    ),
    LibraryExercise(
      name: 'Barbell Row',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 4,
      defaultReps: 8,
      defaultWeightKg: 55,
    ),
    LibraryExercise(
      name: 'Lat Pulldown',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 10,
      defaultWeightKg: 45,
    ),
    LibraryExercise(
      name: 'Bicep Curl',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 12,
      defaultWeightKg: 12,
    ),
    LibraryExercise(
      name: 'Triceps Extension',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 12,
      defaultWeightKg: 15,
    ),
    LibraryExercise(
      name: 'Leg Press',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 10,
      defaultWeightKg: 120,
    ),
    LibraryExercise(
      name: 'Dumbbell Lunge',
      type: ExerciseType.strength,
      category: 'Strength',
      defaultSets: 3,
      defaultReps: 10,
      defaultWeightKg: 16,
    ),

    // Bodyweight (10)
    LibraryExercise(
      name: 'Push-ups',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 15,
    ),
    LibraryExercise(
      name: 'Pull-ups',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 8,
    ),
    LibraryExercise(
      name: 'Squats',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 15,
    ),
    LibraryExercise(
      name: 'Lunges',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 12,
    ),
    LibraryExercise(
      name: 'Sit-ups',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 20,
    ),
    LibraryExercise(
      name: 'Burpees',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 12,
    ),
    LibraryExercise(
      name: 'Glute Bridge',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 15,
    ),
    LibraryExercise(
      name: 'Mountain Climbers',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 20,
    ),
    LibraryExercise(
      name: 'Bird-dog',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 12,
    ),
    LibraryExercise(
      name: 'Dips',
      type: ExerciseType.bodyweight,
      category: 'Bodyweight',
      defaultSets: 3,
      defaultReps: 10,
    ),

    // Distance (7)
    LibraryExercise(
      name: 'Running',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 5.0,
      defaultDurationMin: 30,
    ),
    LibraryExercise(
      name: 'Jogging',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 3.0,
      defaultDurationMin: 22,
    ),
    LibraryExercise(
      name: 'Walking',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 2.5,
      defaultDurationMin: 25,
    ),
    LibraryExercise(
      name: 'Cycling',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 10.0,
      defaultDurationMin: 30,
    ),
    LibraryExercise(
      name: 'Swimming',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 1.0,
      defaultDurationMin: 25,
    ),
    LibraryExercise(
      name: 'Rowing machine',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 2.0,
      defaultDurationMin: 10,
    ),
    LibraryExercise(
      name: 'Hiking',
      type: ExerciseType.distance,
      category: 'Cardio & Distance',
      defaultDistanceKm: 4.0,
      defaultDurationMin: 60,
    ),

    // Timed & Mobility (8)
    LibraryExercise(
      name: 'Plank',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 3,
      defaultDurationMin: 3,
      defaultHoldSeconds: 60,
    ),
    LibraryExercise(
      name: 'Wall Sit',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 3,
      defaultDurationMin: 3,
      defaultHoldSeconds: 45,
    ),
    LibraryExercise(
      name: 'Yoga Flow',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 0,
      defaultDurationMin: 20,
    ),
    LibraryExercise(
      name: "Child's Pose",
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 0,
      defaultDurationMin: 5,
    ),
    LibraryExercise(
      name: 'Stretching',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 0,
      defaultDurationMin: 10,
    ),
    LibraryExercise(
      name: 'Foam Rolling',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 0,
      defaultDurationMin: 10,
    ),
    LibraryExercise(
      name: 'Meditation',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 0,
      defaultDurationMin: 10,
    ),
    LibraryExercise(
      name: 'Breathing Exercise',
      type: ExerciseType.timed,
      category: 'Timed & Mobility',
      defaultSets: 0,
      defaultDurationMin: 5,
    ),
  ];

  static LibraryExercise? findByName(String name) {
    final target = name.trim().toLowerCase();
    for (final item in all) {
      if (item.name.toLowerCase() == target) return item;
    }
    return null;
  }
}

/// Persists recently used exercise names in [SharedPreferences].
class RecentExercisesStore {
  const RecentExercisesStore(this._prefs);

  final SharedPreferences? _prefs;
  static const String _storageKey = 'dailyvita_recent_exercises';
  static const int maxItems = 6;

  List<String> getRecentNames() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (error) {
      AppLogger.instance.warning(
        'RecentExercisesStore',
        'Failed to decode recent exercises',
        error,
      );
    }
    return const <String>[];
  }

  Future<void> recordUsage(String name) async {
    final trimmed = name.trim();
    if (_prefs == null || trimmed.isEmpty) return;
    final list = getRecentNames()
        .where((e) => e.toLowerCase() != trimmed.toLowerCase())
        .toList();
    list.insert(0, trimmed);
    if (list.length > maxItems) {
      list.removeRange(maxItems, list.length);
    }
    await _prefs.setString(_storageKey, jsonEncode(list));
  }
}
