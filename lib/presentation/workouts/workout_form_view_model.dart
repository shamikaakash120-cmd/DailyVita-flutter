import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/exercise_library.dart';
import '../../core/constants/workout_templates.dart';
import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/utils/units_formatter.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../data/repositories/workout_repository.dart';
import '../../domain/exercise_type.dart';
import '../../providers/app_providers.dart';

/// Editable in-memory draft for an exercise row in [WorkoutFormScreen].
class ExerciseDraft {
  const ExerciseDraft({
    this.id,
    this.createdAt,
    required this.name,
    this.exerciseType = ExerciseType.strength,
    this.sets = 0,
    this.reps = 0,
    this.weightKg = 0.0,
    this.distanceKm,
    this.durationMin,
    this.holdSeconds,
    this.addedWeightKg,
  });

  final String? id;
  final DateTime? createdAt;
  final String name;
  final ExerciseType exerciseType;
  final int sets;
  final int reps;
  final double weightKg;
  final double? distanceKm;
  final double? durationMin;
  final int? holdSeconds;
  final double? addedWeightKg;

  String formattedSummary(
    WeightUnit weightUnit, [
    DistanceUnit distanceUnit = DistanceUnit.km,
  ]) {
    return ExerciseMetrics.formatSummary(
      type: exerciseType,
      sets: sets,
      reps: reps,
      weightKg: weightKg,
      addedWeightKg: addedWeightKg,
      distanceKm: distanceKm,
      durationMin: durationMin,
      holdSeconds: holdSeconds,
      weightUnit: weightUnit,
      distanceUnit: distanceUnit,
    );
  }

  String get summary => formattedSummary(WeightUnit.kg, DistanceUnit.km);
}

/// Immutable form state for creating or editing a workout.
class WorkoutFormState {
  const WorkoutFormState({
    this.workoutId,
    this.existingWorkout,
    this.isLoading = false,
    this.isSaving = false,
    this.isDeleting = false,
    this.isDirty = false,
    this.name = '',
    this.type = WorkoutType.strength,
    this.durationText = '',
    required this.performedAt,
    this.notes = '',
    this.exercises = const [],
    this.removedExerciseIds = const [],
    this.loadError,
  });

  final String? workoutId;
  final Workout? existingWorkout;
  final bool isLoading;
  final bool isSaving;
  final bool isDeleting;
  final bool isDirty;
  final String name;
  final WorkoutType type;
  final String durationText;
  final DateTime performedAt;
  final String notes;
  final List<ExerciseDraft> exercises;
  final List<String> removedExerciseIds;
  final String? loadError;

  bool get isEditMode => workoutId != null;

  int get suggestedDurationMin {
    final sum = exercises.fold<double>(
      0.0,
      (acc, e) => acc + (e.durationMin ?? 0.0),
    );
    return sum.round();
  }

  WorkoutFormState copyWith({
    Workout? existingWorkout,
    bool? isLoading,
    bool? isSaving,
    bool? isDeleting,
    bool? isDirty,
    String? name,
    WorkoutType? type,
    String? durationText,
    DateTime? performedAt,
    String? notes,
    List<ExerciseDraft>? exercises,
    List<String>? removedExerciseIds,
    String? loadError,
  }) {
    return WorkoutFormState(
      workoutId: workoutId,
      existingWorkout: existingWorkout ?? this.existingWorkout,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isDeleting: isDeleting ?? this.isDeleting,
      isDirty: isDirty ?? this.isDirty,
      name: name ?? this.name,
      type: type ?? this.type,
      durationText: durationText ?? this.durationText,
      performedAt: performedAt ?? this.performedAt,
      notes: notes ?? this.notes,
      exercises: exercises ?? this.exercises,
      removedExerciseIds: removedExerciseIds ?? this.removedExerciseIds,
      loadError: loadError,
    );
  }
}

/// ViewModel managing create/edit workout state, exercises, and atomic saves.
class WorkoutFormNotifier extends Notifier<WorkoutFormState> {
  WorkoutFormNotifier(this.workoutId);

  final String? workoutId;
  bool _loaded = false;

  @override
  WorkoutFormState build() {
    final initial = WorkoutFormState(
      workoutId: workoutId,
      isLoading: workoutId != null,
      performedAt: DateTime.now(),
    );
    if (workoutId != null && !_loaded) {
      _loaded = true;
      Future<void>.microtask(_loadWorkout);
    }
    return initial;
  }

  Future<void> _loadWorkout() async {
    final id = workoutId;
    final userId = ref.read(currentUserIdProvider);
    if (id == null || userId == null) {
      state = state.copyWith(
        isLoading: false,
        loadError: 'You must be signed in to edit a workout.',
      );
      return;
    }

    try {
      final repo = ref.read(workoutRepositoryProvider);
      final workout = await repo.getWorkoutById(id);
      if (workout == null) {
        state = state.copyWith(
          isLoading: false,
          loadError: 'Workout not found.',
        );
        return;
      }

      final exercises = await repo.getExercisesForWorkout(userId, id);
      final normalizedType = workout.type == WorkoutType.home
          ? WorkoutType.bodyweight
          : workout.type;
      state = state.copyWith(
        isLoading: false,
        existingWorkout: workout,
        name: workout.name,
        type: normalizedType,
        durationText: '${workout.durationMin}',
        performedAt: workout.performedAt,
        notes: workout.notes ?? '',
        exercises: exercises
            .map(
              (e) => ExerciseDraft(
                id: e.id,
                createdAt: e.createdAt,
                name: e.name,
                exerciseType: e.exerciseType,
                sets: e.sets,
                reps: e.reps,
                weightKg: e.weightKg,
                distanceKm: e.distanceKm,
                durationMin: e.durationMin,
                holdSeconds: e.holdSeconds,
                addedWeightKg: e.addedWeightKg,
              ),
            )
            .toList(),
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        loadError: 'Could not load workout details.',
      );
    }
  }

  void setName(String value) {
    state = state.copyWith(name: value, isDirty: true);
  }

  void setType(WorkoutType type) {
    state = state.copyWith(type: type, isDirty: true);
  }

  void setDurationText(String value) {
    state = state.copyWith(durationText: value, isDirty: true);
  }

  void setPerformedAt(DateTime value) {
    state = state.copyWith(performedAt: value, isDirty: true);
  }

  void setNotes(String value) {
    state = state.copyWith(notes: value, isDirty: true);
  }

  void applyTemplate(WorkoutTemplate template) {
    final removedIds = <String>[
      ...state.removedExerciseIds,
      ...state.exercises.where((e) => e.id != null).map((e) => e.id!),
    ];
    state = state.copyWith(
      name: template.title,
      type: template.type,
      durationText: '${template.estimatedDurationMin}',
      exercises: template.exercises
          .map(
            (e) => ExerciseDraft(
              name: e.name,
              exerciseType: e.type,
              sets: e.sets,
              reps: e.reps,
              weightKg: e.weightKg,
              addedWeightKg: e.addedWeightKg,
              distanceKm: e.distanceKm,
              durationMin: e.durationMin,
              holdSeconds: e.holdSeconds,
            ),
          )
          .toList(),
      removedExerciseIds: removedIds,
      isDirty: true,
    );
  }

  void addExercise(ExerciseDraft draft) {
    final nextExercises = [...state.exercises, draft];
    var nextDuration = state.durationText;
    final currentDuration = int.tryParse(state.durationText.trim()) ?? 0;
    if (currentDuration <= 0 && (draft.durationMin ?? 0) > 0) {
      final sum = nextExercises.fold<double>(
        0.0,
        (acc, e) => acc + (e.durationMin ?? 0.0),
      );
      if (sum > 0) nextDuration = '${sum.round()}';
    }
    state = state.copyWith(
      exercises: nextExercises,
      durationText: nextDuration,
      isDirty: true,
    );
  }

  void updateExercise(int index, ExerciseDraft draft) {
    final updated = [...state.exercises];
    updated[index] = draft;
    state = state.copyWith(exercises: updated, isDirty: true);
  }

  void removeExercise(int index) {
    final updated = [...state.exercises];
    final removed = updated.removeAt(index);
    final removedIds = [...state.removedExerciseIds];
    if (removed.id != null) {
      removedIds.add(removed.id!);
    }
    state = state.copyWith(
      exercises: updated,
      removedExerciseIds: removedIds,
      isDirty: true,
    );
  }

  void reorderExercises(int oldIndex, int newIndex) {
    final updated = [...state.exercises];
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);
    state = state.copyWith(exercises: updated, isDirty: true);
  }

  Future<Result<String>> save() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      return const Failure(
        AuthException('Please sign in to save your workout.'),
      );
    }

    final duration = int.tryParse(state.durationText.trim()) ?? 0;
    state = state.copyWith(isSaving: true);

    final result =
        await ref.read(workoutRepositoryProvider).saveWorkoutWithExercises(
              userId: userId,
              existingWorkout: state.existingWorkout,
              name: state.name,
              type: state.type,
              durationMin: duration,
              performedAt: state.performedAt,
              notes: state.notes,
              exercises: state.exercises
                  .map(
                    (e) => WorkoutExerciseInput(
                      id: e.id,
                      createdAt: e.createdAt,
                      name: e.name,
                      exerciseType: e.exerciseType,
                      sets: e.sets,
                      reps: e.reps,
                      weightKg: e.weightKg,
                      distanceKm: e.distanceKm,
                      durationMin: e.durationMin,
                      holdSeconds: e.holdSeconds,
                      addedWeightKg: e.addedWeightKg,
                    ),
                  )
                  .toList(),
              removedExerciseIds: state.removedExerciseIds,
            );

    if (result.isSuccess) {
      final recent = RecentExercisesStore(ref.read(sharedPreferencesProvider));
      for (final ex in state.exercises) {
        await recent.recordUsage(ex.name);
      }
    }

    state = state.copyWith(
      isSaving: false,
      isDirty: result.isFailure ? state.isDirty : false,
    );
    return result;
  }

  Future<Result<void>> delete() async {
    final id = workoutId;
    if (id == null) {
      return const Success(null);
    }
    state = state.copyWith(isDeleting: true);
    final result = await ref.read(workoutRepositoryProvider).deleteWorkout(id);
    state = state.copyWith(
      isDeleting: false,
      isDirty: result.isFailure ? state.isDirty : false,
    );
    return result;
  }
}

final workoutFormProvider = NotifierProvider.autoDispose
    .family<WorkoutFormNotifier, WorkoutFormState, String?>(
  WorkoutFormNotifier.new,
);
