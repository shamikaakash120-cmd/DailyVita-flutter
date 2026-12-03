import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/utils/units_formatter.dart';
import '../../data/local/app_database.dart';
import '../../data/local/tables.dart';
import '../../data/repositories/workout_repository.dart';
import '../../providers/app_providers.dart';

/// Editable in-memory draft for an exercise row in [WorkoutFormScreen].
class ExerciseDraft {
  const ExerciseDraft({
    this.id,
    this.createdAt,
    required this.name,
    required this.sets,
    required this.reps,
    required this.weightKg,
  });

  final String? id;
  final DateTime? createdAt;
  final String name;
  final int sets;
  final int reps;
  final double weightKg;

  String formattedSummary(WeightUnit unit) {
    final weightLabel = UnitsFormatter.formatWeight(weightKg, unit);
    return '$sets sets x $reps reps, $weightLabel';
  }

  String get summary => formattedSummary(WeightUnit.kg);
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
      state = state.copyWith(
        isLoading: false,
        existingWorkout: workout,
        name: workout.name,
        type: workout.type,
        durationText: '${workout.durationMin}',
        performedAt: workout.performedAt,
        notes: workout.notes ?? '',
        exercises: exercises
            .map(
              (e) => ExerciseDraft(
                id: e.id,
                createdAt: e.createdAt,
                name: e.name,
                sets: e.sets,
                reps: e.reps,
                weightKg: e.weightKg,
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

  void addExercise(ExerciseDraft draft) {
    state = state.copyWith(
      exercises: [...state.exercises, draft],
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
                      sets: e.sets,
                      reps: e.reps,
                      weightKg: e.weightKg,
                    ),
                  )
                  .toList(),
              removedExerciseIds: state.removedExerciseIds,
            );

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
