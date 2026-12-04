import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/result.dart';
import '../../core/utils/units_formatter.dart';
import '../../data/local/app_database.dart';
import '../../data/repositories/workout_repository.dart';
import '../../domain/exercise_type.dart';
import '../../domain/workout_session_calculator.dart';
import '../../providers/app_providers.dart';
import '../profile/profile_view_model.dart';

/// State for a single set row inside an active workout session.
@immutable
class SessionSetRowState {
  const SessionSetRowState({
    required this.setIndex,
    this.previousLabel = '—',
    this.repsText = '',
    this.weightText = '',
    this.distanceText = '',
    this.durationSec = 0,
    this.targetDurationSec = 0,
    this.isCountdown = false,
    this.isTimerRunning = false,
    this.completed = false,
    this.isPersonalBest = false,
    this.completedAt,
  });

  final int setIndex;
  final String previousLabel;
  final String repsText;
  final String weightText;
  final String distanceText;
  final int durationSec;
  final int targetDurationSec;
  final bool isCountdown;
  final bool isTimerRunning;
  final bool completed;
  final bool isPersonalBest;
  final DateTime? completedAt;

  SessionSetRowState copyWith({
    int? setIndex,
    String? previousLabel,
    String? repsText,
    String? weightText,
    String? distanceText,
    int? durationSec,
    int? targetDurationSec,
    bool? isCountdown,
    bool? isTimerRunning,
    bool? completed,
    bool? isPersonalBest,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return SessionSetRowState(
      setIndex: setIndex ?? this.setIndex,
      previousLabel: previousLabel ?? this.previousLabel,
      repsText: repsText ?? this.repsText,
      weightText: weightText ?? this.weightText,
      distanceText: distanceText ?? this.distanceText,
      durationSec: durationSec ?? this.durationSec,
      targetDurationSec: targetDurationSec ?? this.targetDurationSec,
      isCountdown: isCountdown ?? this.isCountdown,
      isTimerRunning: isTimerRunning ?? this.isTimerRunning,
      completed: completed ?? this.completed,
      isPersonalBest: isPersonalBest ?? this.isPersonalBest,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'setIndex': setIndex,
        'repsText': repsText,
        'weightText': weightText,
        'distanceText': distanceText,
        'durationSec': durationSec,
        'targetDurationSec': targetDurationSec,
        'isCountdown': isCountdown,
        'completed': completed,
        'isPersonalBest': isPersonalBest,
        'completedAt': completedAt?.toIso8601String(),
      };

  static SessionSetRowState fromJson(
    Map<String, dynamic> map, {
    required String previousLabel,
  }) {
    return SessionSetRowState(
      setIndex: (map['setIndex'] as num?)?.toInt() ?? 0,
      previousLabel: previousLabel,
      repsText: (map['repsText'] as String?) ?? '',
      weightText: (map['weightText'] as String?) ?? '',
      distanceText: (map['distanceText'] as String?) ?? '',
      durationSec: (map['durationSec'] as num?)?.toInt() ?? 0,
      targetDurationSec: (map['targetDurationSec'] as num?)?.toInt() ?? 0,
      isCountdown: (map['isCountdown'] as bool?) ?? false,
      completed: (map['completed'] as bool?) ?? false,
      isPersonalBest: (map['isPersonalBest'] as bool?) ?? false,
      completedAt: map['completedAt'] is String
          ? DateTime.tryParse(map['completedAt'] as String)
          : null,
    );
  }
}

/// Expandable exercise block inside an active workout session.
@immutable
class SessionExerciseState {
  const SessionExerciseState({
    required this.exercise,
    required this.sets,
    this.isExpanded = true,
    this.previousBest,
  });

  final WorkoutExercise exercise;
  final List<SessionSetRowState> sets;
  final bool isExpanded;
  final ExerciseBest? previousBest;

  int get completedCount => sets.where((s) => s.completed).length;

  SessionExerciseState copyWith({
    List<SessionSetRowState>? sets,
    bool? isExpanded,
    ExerciseBest? previousBest,
  }) {
    return SessionExerciseState(
      exercise: exercise,
      sets: sets ?? this.sets,
      isExpanded: isExpanded ?? this.isExpanded,
      previousBest: previousBest ?? this.previousBest,
    );
  }
}

/// Immutable state for [WorkoutSessionScreen].
@immutable
class WorkoutSessionState {
  const WorkoutSessionState({
    required this.workoutId,
    this.workout,
    this.exercises = const [],
    this.isLoading = true,
    this.isSaving = false,
    this.showSummary = false,
    this.loadError,
    required this.startedAt,
    this.elapsedSec = 0,
    this.restTimer = const RestTimerState(),
  });

  final String workoutId;
  final Workout? workout;
  final List<SessionExerciseState> exercises;
  final bool isLoading;
  final bool isSaving;
  final bool showSummary;
  final String? loadError;
  final DateTime startedAt;
  final int elapsedSec;
  final RestTimerState restTimer;

  int get totalSets =>
      exercises.fold<int>(0, (sum, e) => sum + e.sets.length);

  int get completedSets =>
      exercises.fold<int>(0, (sum, e) => sum + e.completedCount);

  double get progress =>
      totalSets <= 0 ? 0.0 : (completedSets / totalSets).clamp(0.0, 1.0);

  WorkoutSessionState copyWith({
    Workout? workout,
    List<SessionExerciseState>? exercises,
    bool? isLoading,
    bool? isSaving,
    bool? showSummary,
    String? loadError,
    DateTime? startedAt,
    int? elapsedSec,
    RestTimerState? restTimer,
  }) {
    return WorkoutSessionState(
      workoutId: workoutId,
      workout: workout ?? this.workout,
      exercises: exercises ?? this.exercises,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      showSummary: showSummary ?? this.showSummary,
      loadError: loadError,
      startedAt: startedAt ?? this.startedAt,
      elapsedSec: elapsedSec ?? this.elapsedSec,
      restTimer: restTimer ?? this.restTimer,
    );
  }
}

/// Pure serialization helpers for restoring an interrupted workout session.
abstract final class SessionPersistenceCodec {
  static String storageKey(String workoutId) =>
      'daily_vita_active_session_$workoutId';

  static String encode({
    required DateTime startedAt,
    required List<SessionExerciseState> exercises,
  }) {
    return jsonEncode({
      'startedAt': startedAt.toIso8601String(),
      'exercises': {
        for (final ex in exercises)
          ex.exercise.id: ex.sets.map((s) => s.toJson()).toList(),
      },
    });
  }

  static ({
    DateTime? startedAt,
    Map<String, List<Map<String, dynamic>>> setsByExerciseId,
  })? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final startedAt = decoded['startedAt'] is String
          ? DateTime.tryParse(decoded['startedAt'] as String)
          : null;
      final rawEx = decoded['exercises'];
      final setsMap = <String, List<Map<String, dynamic>>>{};
      if (rawEx is Map<String, dynamic>) {
        for (final entry in rawEx.entries) {
          if (entry.value is List) {
            setsMap[entry.key] = (entry.value as List)
                .whereType<Map<String, dynamic>>()
                .toList();
          }
        }
      }
      return (startedAt: startedAt, setsByExerciseId: setsMap);
    } catch (_) {
      return null;
    }
  }
}

class WorkoutSessionNotifier extends Notifier<WorkoutSessionState> {
  WorkoutSessionNotifier(this.workoutId);

  final String workoutId;
  Timer? _ticker;
  bool _loaded = false;

  @override
  WorkoutSessionState build() {
    ref.onDispose(() {
      _ticker?.cancel();
      _ticker = null;
    });

    if (!_loaded) {
      _loaded = true;
      Future<void>.microtask(_initSession);
    }

    return WorkoutSessionState(
      workoutId: workoutId,
      startedAt: DateTime.now(),
    );
  }

  Future<void> _initSession() async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) {
      state = state.copyWith(
        isLoading: false,
        loadError: 'Please sign in to start a workout.',
      );
      return;
    }

    try {
      final repo = ref.read(workoutRepositoryProvider);
      final workout = await repo.getWorkoutById(workoutId);
      if (workout == null) {
        state = state.copyWith(
          isLoading: false,
          loadError: 'Workout not found.',
        );
        return;
      }

      final exercises = await repo.getExercisesForWorkout(userId, workoutId);
      final history = await repo.getExerciseHistory(userId);
      final units = ref.read(unitsProvider);

      final prefs = await _getPrefs();
      final saved = SessionPersistenceCodec.decode(
        prefs?.getString(SessionPersistenceCodec.storageKey(workoutId)),
      );
      final startedAt = saved?.startedAt ?? DateTime.now();

      final builtExercises = <SessionExerciseState>[];
      for (final ex in exercises) {
        final key = ex.name.trim().toLowerCase();
        final hist = history[key];
        final lastSets = hist?.lastSets ?? const <SetLog>[];
        final savedRows = saved?.setsByExerciseId[ex.id];

        final List<SessionSetRowState> rows;
        if (savedRows != null && savedRows.isNotEmpty) {
          rows = [
            for (var i = 0; i < savedRows.length; i++)
              SessionSetRowState.fromJson(
                savedRows[i],
                previousLabel: _formatPreviousLabel(
                  ex.exerciseType,
                  i < lastSets.length ? lastSets[i] : null,
                  units,
                ),
              ),
          ];
        } else {
          rows = _buildInitialSets(ex, lastSets, units);
        }

        builtExercises.add(
          SessionExerciseState(
            exercise: ex,
            sets: rows,
            previousBest: hist?.best,
          ),
        );
      }

      state = state.copyWith(
        workout: workout,
        exercises: builtExercises,
        isLoading: false,
        startedAt: startedAt,
        elapsedSec: DateTime.now().difference(startedAt).inSeconds.clamp(0, 86400),
      );
      _startTicker();
      await _persist();
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        loadError: 'Unable to load workout session.',
      );
    }
  }

  Future<SharedPreferences?> _getPrefs() async {
    final injected = ref.read(sharedPreferencesProvider);
    if (injected != null) return injected;
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist() async {
    final prefs = await _getPrefs();
    if (prefs == null) return;
    await prefs.setString(
      SessionPersistenceCodec.storageKey(workoutId),
      SessionPersistenceCodec.encode(
        startedAt: state.startedAt,
        exercises: state.exercises,
      ),
    );
  }

  Future<void> _clearPersisted() async {
    final prefs = await _getPrefs();
    await prefs?.remove(SessionPersistenceCodec.storageKey(workoutId));
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.showSummary) return;
      final elapsed =
          DateTime.now().difference(state.startedAt).inSeconds.clamp(0, 86400);

      var nextRest = state.restTimer;
      if (nextRest.isActive) {
        final tickRes = nextRest.tick();
        nextRest = tickRes.state;
        if (tickRes.finished) {
          HapticFeedback.heavyImpact();
        }
      }

      var exercisesChanged = false;
      final nextExercises = <SessionExerciseState>[];
      for (final ex in state.exercises) {
        var setsChanged = false;
        final nextSets = <SessionSetRowState>[];
        for (final s in ex.sets) {
          if (s.isTimerRunning) {
            setsChanged = true;
            exercisesChanged = true;
            if (s.isCountdown) {
              final nextSec = (s.durationSec - 1).clamp(0, 86400);
              nextSets.add(
                s.copyWith(
                  durationSec: nextSec,
                  isTimerRunning: nextSec > 0,
                ),
              );
              if (nextSec == 0) {
                HapticFeedback.heavyImpact();
              }
            } else {
              nextSets.add(s.copyWith(durationSec: s.durationSec + 1));
            }
          } else {
            nextSets.add(s);
          }
        }
        nextExercises.add(setsChanged ? ex.copyWith(sets: nextSets) : ex);
      }

      state = state.copyWith(
        elapsedSec: elapsed,
        restTimer: nextRest,
        exercises: exercisesChanged ? nextExercises : null,
      );
    });
  }

  List<SessionSetRowState> _buildInitialSets(
    WorkoutExercise ex,
    List<SetLog> lastSets,
    UnitsPreference units,
  ) {
    switch (ex.exerciseType) {
      case ExerciseType.strength:
      case ExerciseType.bodyweight:
        final count = ex.sets > 0 ? ex.sets : 1;
        return [
          for (var i = 0; i < count; i++)
            _buildStrengthOrBodyweightRow(ex, i, lastSets, units),
        ];
      case ExerciseType.distance:
        final prev = lastSets.isNotEmpty ? lastSets.first : null;
        final distKm = prev?.distanceKm ?? ex.distanceKm ?? 0.0;
        final distStr = distKm > 0
            ? UnitsFormatter.formatDistance(
                distKm,
                units.distanceUnit,
                includeUnit: false,
              )
            : '';
        final durSec = prev?.durationSec ??
            ((ex.durationMin ?? 0) * 60).round();
        return [
          SessionSetRowState(
            setIndex: 0,
            previousLabel: _formatPreviousLabel(ex.exerciseType, prev, units),
            distanceText: distStr,
            durationSec: durSec,
          ),
        ];
      case ExerciseType.timed:
        final prev = lastSets.isNotEmpty ? lastSets.first : null;
        final holdSec = ex.holdSeconds ??
            ((ex.durationMin ?? 1) * 60).round();
        final isCountdown = holdSec > 0;
        return [
          SessionSetRowState(
            setIndex: 0,
            previousLabel: _formatPreviousLabel(ex.exerciseType, prev, units),
            durationSec: holdSec,
            targetDurationSec: holdSec,
            isCountdown: isCountdown,
          ),
        ];
    }
  }

  SessionSetRowState _buildStrengthOrBodyweightRow(
    WorkoutExercise ex,
    int index,
    List<SetLog> lastSets,
    UnitsPreference units,
  ) {
    final prev = index < lastSets.length ? lastSets[index] : null;
    final reps = prev?.reps ?? ex.reps;
    final weightKg = prev?.weightKg ??
        (ex.exerciseType == ExerciseType.strength
            ? ex.weightKg
            : (ex.addedWeightKg ?? 0.0));
    final displayWeight = UnitsFormatter.kgToDisplay(weightKg, units.weightUnit);
    final weightStr = displayWeight <= 0
        ? '0'
        : (displayWeight == displayWeight.roundToDouble()
            ? '${displayWeight.toInt()}'
            : displayWeight.toStringAsFixed(1));

    return SessionSetRowState(
      setIndex: index,
      previousLabel: _formatPreviousLabel(ex.exerciseType, prev, units),
      repsText: reps > 0 ? '$reps' : '',
      weightText: weightStr,
    );
  }

  String _formatPreviousLabel(
    ExerciseType type,
    SetLog? prev,
    UnitsPreference units,
  ) {
    if (prev == null) return '—';
    switch (type) {
      case ExerciseType.strength:
      case ExerciseType.bodyweight:
        final r = prev.reps ?? 0;
        final w = prev.weightKg ?? 0.0;
        final wStr = UnitsFormatter.formatWeight(w, units.weightUnit);
        return '$r × $wStr';
      case ExerciseType.distance:
        final d = prev.distanceKm ?? 0.0;
        final dStr = UnitsFormatter.formatDistanceDecimal(d, units.distanceUnit);
        final tStr = WorkoutSessionCalculator.formatMmSs(prev.durationSec ?? 0);
        return '$dStr • $tStr';
      case ExerciseType.timed:
        return WorkoutSessionCalculator.formatMmSs(prev.durationSec ?? 0);
    }
  }

  void toggleExpanded(int exerciseIndex) {
    final updated = [...state.exercises];
    updated[exerciseIndex] = updated[exerciseIndex].copyWith(
      isExpanded: !updated[exerciseIndex].isExpanded,
    );
    state = state.copyWith(exercises: updated);
  }

  void addSet(int exerciseIndex) {
    final updated = [...state.exercises];
    final ex = updated[exerciseIndex];
    final lastRow = ex.sets.isNotEmpty ? ex.sets.last : null;
    final newRow = SessionSetRowState(
      setIndex: ex.sets.length,
      previousLabel: '—',
      repsText: lastRow?.repsText ?? '',
      weightText: lastRow?.weightText ?? '0',
    );
    updated[exerciseIndex] = ex.copyWith(sets: [...ex.sets, newRow]);
    state = state.copyWith(exercises: updated);
    _persist();
  }

  void updateSetFields(
    int exerciseIndex,
    int setIndex, {
    String? repsText,
    String? weightText,
    String? distanceText,
  }) {
    final updated = [...state.exercises];
    final ex = updated[exerciseIndex];
    final sets = [...ex.sets];
    sets[setIndex] = sets[setIndex].copyWith(
      repsText: repsText,
      weightText: weightText,
      distanceText: distanceText,
    );
    updated[exerciseIndex] = ex.copyWith(sets: sets);
    state = state.copyWith(exercises: updated);
    _persist();
  }

  void toggleExerciseTimer(int exerciseIndex, int setIndex) {
    final updated = [...state.exercises];
    final ex = updated[exerciseIndex];
    final sets = [...ex.sets];
    final row = sets[setIndex];
    sets[setIndex] = row.copyWith(isTimerRunning: !row.isTimerRunning);
    updated[exerciseIndex] = ex.copyWith(sets: sets);
    state = state.copyWith(exercises: updated);
  }

  void resetExerciseTimer(int exerciseIndex, int setIndex) {
    final updated = [...state.exercises];
    final ex = updated[exerciseIndex];
    final sets = [...ex.sets];
    final row = sets[setIndex];
    sets[setIndex] = row.copyWith(
      isTimerRunning: false,
      durationSec: row.isCountdown ? row.targetDurationSec : 0,
    );
    updated[exerciseIndex] = ex.copyWith(sets: sets);
    state = state.copyWith(exercises: updated);
    _persist();
  }

  /// Completes or uncompletes a set. Returns a validation error message if
  /// the set inputs are invalid, or `null` on success.
  String? toggleSetCompleted(int exerciseIndex, int setIndex) {
    final updated = [...state.exercises];
    final exState = updated[exerciseIndex];
    final sets = [...exState.sets];
    final row = sets[setIndex];

    if (row.completed) {
      sets[setIndex] = row.copyWith(
        completed: false,
        isPersonalBest: false,
        clearCompletedAt: true,
      );
      updated[exerciseIndex] = exState.copyWith(sets: sets);
      state = state.copyWith(exercises: updated);
      _persist();
      return null;
    }

    final units = ref.read(unitsProvider);
    final type = exState.exercise.exerciseType;

    final int? reps = int.tryParse(row.repsText.trim());
    final double? rawWeight = row.weightText.trim().isEmpty
        ? 0.0
        : double.tryParse(row.weightText.trim());
    final double? weightKg = rawWeight == null
        ? null
        : UnitsFormatter.displayToKg(rawWeight, units.weightUnit);
    final double? rawDist = double.tryParse(row.distanceText.trim());
    final double? distKm = rawDist == null
        ? null
        : UnitsFormatter.displayToKm(rawDist, units.distanceUnit);
    final int? durationSec = row.isCountdown && row.targetDurationSec > 0
        ? (row.targetDurationSec - row.durationSec).clamp(1, 86400)
        : (row.durationSec > 0 ? row.durationSec : null);

    final error = WorkoutSessionCalculator.validateSetEntry(
      type: type,
      reps: reps,
      weightKg: weightKg,
      distanceKm: distKm,
      durationSec: durationSec,
    );
    if (error != null) return error;

    // Evaluate against historical best AND earlier completed sets in this session.
    var runningBest = exState.previousBest;
    for (final s in sets) {
      if (!s.completed) continue;
      final sw = double.tryParse(s.weightText.trim());
      final sr = int.tryParse(s.repsText.trim());
      final sd = double.tryParse(s.distanceText.trim());
      runningBest = WorkoutSessionCalculator.mergeBest(
        current: runningBest,
        type: type,
        reps: sr,
        weightKg: sw == null
            ? null
            : UnitsFormatter.displayToKg(sw, units.weightUnit),
        durationSec: s.durationSec,
        distanceKm: sd == null
            ? null
            : UnitsFormatter.displayToKm(sd, units.distanceUnit),
      );
    }

    final isPr = WorkoutSessionCalculator.isPersonalBest(
      type: type,
      previousBest: runningBest,
      reps: reps,
      weightKg: weightKg,
      durationSec: durationSec,
      distanceKm: distKm,
    );

    if (isPr) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }

    sets[setIndex] = row.copyWith(
      completed: true,
      isTimerRunning: false,
      isPersonalBest: isPr,
      completedAt: DateTime.now(),
    );
    updated[exerciseIndex] = exState.copyWith(sets: sets);

    state = state.copyWith(
      exercises: updated,
      restTimer: state.restTimer.start(),
    );
    _persist();
    return null;
  }

  void adjustRestTimer(int deltaSec) {
    state = state.copyWith(restTimer: state.restTimer.adjust(deltaSec));
  }

  void skipRestTimer() {
    state = state.copyWith(restTimer: state.restTimer.skip());
  }

  void openSummary() {
    state = state.copyWith(showSummary: true);
  }

  void closeSummary() {
    state = state.copyWith(showSummary: false);
  }

  SessionSummaryTotals computeSummary() {
    final units = ref.read(unitsProvider);
    final bodyWeightKg = ref.read(profileGoalsProvider).value?.bodyWeightKg;
    final completed = <CompletedSetData>[];

    for (final ex in state.exercises) {
      final type = ex.exercise.exerciseType;
      for (final s in ex.sets) {
        if (!s.completed) continue;
        final rawW = double.tryParse(s.weightText.trim());
        final rawD = double.tryParse(s.distanceText.trim());
        completed.add(
          CompletedSetData(
            exerciseType: type,
            reps: int.tryParse(s.repsText.trim()),
            weightKg: rawW == null
                ? null
                : UnitsFormatter.displayToKg(rawW, units.weightUnit),
            durationSec: s.durationSec,
            distanceKm: rawD == null
                ? null
                : UnitsFormatter.displayToKm(rawD, units.distanceUnit),
            isPersonalBest: s.isPersonalBest,
          ),
        );
      }
    }

    return WorkoutSessionCalculator.computeSessionTotals(
      elapsedSec: state.elapsedSec,
      completedSets: completed,
      bodyWeightKg: bodyWeightKg,
      workoutTypeName: state.workout?.type.name ?? 'strength',
    );
  }

  Future<Result<void>> saveWorkout() async {
    final workout = state.workout;
    if (workout == null) {
      return const Failure(StorageException('Workout not loaded.'));
    }

    final units = ref.read(unitsProvider);
    final inputs = <SessionSetInput>[];
    for (final ex in state.exercises) {
      for (final s in ex.sets) {
        if (!s.completed) continue;
        final rawW = double.tryParse(s.weightText.trim());
        final rawD = double.tryParse(s.distanceText.trim());
        final durSec = s.isCountdown && s.targetDurationSec > 0
            ? (s.targetDurationSec - s.durationSec).clamp(1, 86400)
            : (s.durationSec > 0 ? s.durationSec : null);

        inputs.add(
          SessionSetInput(
            exerciseId: ex.exercise.id,
            setIndex: s.setIndex,
            reps: int.tryParse(s.repsText.trim()),
            weightKg: rawW == null
                ? null
                : UnitsFormatter.displayToKg(rawW, units.weightUnit),
            durationSec: durSec,
            distanceKm: rawD == null
                ? null
                : UnitsFormatter.displayToKm(rawD, units.distanceUnit),
            isPersonalBest: s.isPersonalBest,
            completedAt: s.completedAt ?? DateTime.now(),
          ),
        );
      }
    }

    if (inputs.isEmpty) {
      return const Failure(
        ValidationException('Complete at least one set before saving.'),
      );
    }

    state = state.copyWith(isSaving: true);
    final durationMin = (state.elapsedSec / 60.0).ceil().clamp(1, 1440);
    final res = await ref.read(workoutRepositoryProvider).saveWorkoutSession(
          workout: workout,
          performedAt: state.startedAt,
          durationMin: durationMin,
          completedSets: inputs,
        );

    state = state.copyWith(isSaving: false);
    if (res.isSuccess) {
      HapticFeedback.heavyImpact();
      await _clearPersisted();
    }
    return res;
  }

  Future<void> discardWorkout() async {
    await _clearPersisted();
  }
}

final workoutSessionProvider = NotifierProvider.autoDispose
    .family<WorkoutSessionNotifier, WorkoutSessionState, String>(
  WorkoutSessionNotifier.new,
);
