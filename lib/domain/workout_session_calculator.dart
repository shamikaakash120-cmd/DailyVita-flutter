import 'exercise_type.dart';

/// Historical personal-best benchmarks for a single exercise name.
class ExerciseBest {
  const ExerciseBest({
    this.maxWeightKg = 0.0,
    this.max1RM = 0.0,
    this.maxReps = 0,
    this.maxDistanceKm = 0.0,
    this.bestPaceSecPerKm,
  });

  final double maxWeightKg;
  final double max1RM;
  final int maxReps;
  final double maxDistanceKm;
  final double? bestPaceSecPerKm;

  ExerciseBest copyWith({
    double? maxWeightKg,
    double? max1RM,
    int? maxReps,
    double? maxDistanceKm,
    double? bestPaceSecPerKm,
  }) {
    return ExerciseBest(
      maxWeightKg: maxWeightKg ?? this.maxWeightKg,
      max1RM: max1RM ?? this.max1RM,
      maxReps: maxReps ?? this.maxReps,
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
      bestPaceSecPerKm: bestPaceSecPerKm ?? this.bestPaceSecPerKm,
    );
  }
}

/// Completed set input used for summary calculations and PR evaluation.
class CompletedSetData {
  const CompletedSetData({
    required this.exerciseType,
    this.reps,
    this.weightKg,
    this.durationSec,
    this.distanceKm,
    this.isPersonalBest = false,
  });

  final ExerciseType exerciseType;
  final int? reps;
  final double? weightKg;
  final int? durationSec;
  final double? distanceKm;
  final bool isPersonalBest;
}

/// Summary totals for a finished workout session.
class SessionSummaryTotals {
  const SessionSummaryTotals({
    required this.elapsedSec,
    required this.totalVolumeKg,
    required this.setsCompleted,
    required this.totalDistanceKm,
    required this.prCount,
    this.estimatedCalories,
  });

  final int elapsedSec;
  final double totalVolumeKg;
  final int setsCompleted;
  final double totalDistanceKm;
  final int prCount;
  final int? estimatedCalories;
}

/// Pure-Dart state for the in-app rest countdown timer.
class RestTimerState {
  const RestTimerState({
    this.remainingSec = 0,
    this.totalSec = defaultRestSec,
    this.isActive = false,
  });

  static const int defaultRestSec = 90;
  static const int minRestSec = 15;
  static const int maxRestSec = 600;

  final int remainingSec;
  final int totalSec;
  final bool isActive;

  double get progress =>
      totalSec <= 0 ? 0.0 : (remainingSec / totalSec).clamp(0.0, 1.0);

  RestTimerState start({int seconds = defaultRestSec}) {
    final safe = seconds.clamp(minRestSec, maxRestSec);
    return RestTimerState(
      remainingSec: safe,
      totalSec: safe,
      isActive: true,
    );
  }

  RestTimerState adjust(int deltaSec) {
    if (!isActive) return this;
    final nextRemaining = (remainingSec + deltaSec).clamp(0, maxRestSec);
    if (nextRemaining <= 0) {
      return const RestTimerState(
        remainingSec: 0,
        totalSec: defaultRestSec,
        isActive: false,
      );
    }
    final nextTotal = nextRemaining > totalSec ? nextRemaining : totalSec;
    return RestTimerState(
      remainingSec: nextRemaining,
      totalSec: nextTotal,
      isActive: true,
    );
  }

  RestTimerState skip() {
    return const RestTimerState(
      remainingSec: 0,
      totalSec: defaultRestSec,
      isActive: false,
    );
  }

  /// Advances the timer by 1 second; returns `finished: true` when it hits 0.
  ({RestTimerState state, bool finished}) tick() {
    if (!isActive) return (state: this, finished: false);
    final next = remainingSec - 1;
    if (next <= 0) {
      return (
        state: const RestTimerState(
          remainingSec: 0,
          totalSec: defaultRestSec,
          isActive: false,
        ),
        finished: true,
      );
    }
    return (
      state: RestTimerState(
        remainingSec: next,
        totalSec: totalSec,
        isActive: true,
      ),
      finished: false,
    );
  }
}

/// Pure-Dart formulas for 1RM, PR detection, set validation, and session totals.
abstract final class WorkoutSessionCalculator {
  /// Epley formula: `weight * (1 + reps / 30)`.
  static double epley1RM(double weightKg, int reps) {
    if (!weightKg.isFinite || weightKg <= 0 || reps <= 0) return 0.0;
    if (reps == 1) return weightKg;
    return weightKg * (1.0 + reps / 30.0);
  }

  /// Evaluates whether a completed set beats [previousBest].
  /// Returns `false` when [previousBest] is `null` (first recorded baseline).
  static bool isPersonalBest({
    required ExerciseType type,
    required ExerciseBest? previousBest,
    int? reps,
    double? weightKg,
    int? durationSec,
    double? distanceKm,
  }) {
    if (previousBest == null) return false;
    switch (type) {
      case ExerciseType.strength:
        final w = weightKg ?? 0.0;
        final r = reps ?? 0;
        if (w <= 0 || r <= 0) return false;
        final oneRm = epley1RM(w, r);
        return w > previousBest.maxWeightKg || oneRm > previousBest.max1RM;
      case ExerciseType.bodyweight:
        final r = reps ?? 0;
        if (r <= 0) return false;
        return r > previousBest.maxReps;
      case ExerciseType.distance:
        final d = distanceKm ?? 0.0;
        final sec = durationSec ?? 0;
        if (d <= 0) return false;
        if (d > previousBest.maxDistanceKm) return true;
        if (sec > 0 && previousBest.bestPaceSecPerKm != null) {
          final pace = sec / d;
          return pace < previousBest.bestPaceSecPerKm!;
        }
        return false;
      case ExerciseType.timed:
        return false;
    }
  }

  /// Merges a completed set into [current] best so later sets in the same
  /// session must beat it to earn another PR.
  static ExerciseBest mergeBest({
    required ExerciseBest? current,
    required ExerciseType type,
    int? reps,
    double? weightKg,
    int? durationSec,
    double? distanceKm,
  }) {
    final base = current ?? const ExerciseBest();
    switch (type) {
      case ExerciseType.strength:
        final w = weightKg ?? 0.0;
        final r = reps ?? 0;
        final oneRm = epley1RM(w, r);
        return base.copyWith(
          maxWeightKg: w > base.maxWeightKg ? w : base.maxWeightKg,
          max1RM: oneRm > base.max1RM ? oneRm : base.max1RM,
        );
      case ExerciseType.bodyweight:
        final r = reps ?? 0;
        return base.copyWith(maxReps: r > base.maxReps ? r : base.maxReps);
      case ExerciseType.distance:
        final d = distanceKm ?? 0.0;
        final sec = durationSec ?? 0;
        final pace = (d > 0 && sec > 0) ? sec / d : null;
        final bestPace = (pace != null &&
                (base.bestPaceSecPerKm == null || pace < base.bestPaceSecPerKm!))
            ? pace
            : base.bestPaceSecPerKm;
        return base.copyWith(
          maxDistanceKm: d > base.maxDistanceKm ? d : base.maxDistanceKm,
          bestPaceSecPerKm: bestPace,
        );
      case ExerciseType.timed:
        return base;
    }
  }

  /// Validates a set entry before completion. Returns `null` when valid.
  static String? validateSetEntry({
    required ExerciseType type,
    int? reps,
    double? weightKg,
    double? distanceKm,
    int? durationSec,
  }) {
    switch (type) {
      case ExerciseType.strength:
        if (reps == null || reps < 1 || reps > 500) {
          return 'Enter reps between 1 and 500';
        }
        if (weightKg == null || !weightKg.isFinite || weightKg < 0 || weightKg > 500) {
          return 'Enter weight between 0 and 500 kg';
        }
        return null;
      case ExerciseType.bodyweight:
        if (reps == null || reps < 1 || reps > 500) {
          return 'Enter reps between 1 and 500';
        }
        if (weightKg != null &&
            (!weightKg.isFinite || weightKg < 0 || weightKg > 200)) {
          return 'Enter added weight between 0 and 200 kg';
        }
        return null;
      case ExerciseType.distance:
        if (distanceKm == null ||
            !distanceKm.isFinite ||
            distanceKm < 0.1 ||
            distanceKm > 500) {
          return 'Enter distance between 0.1 and 500 km';
        }
        if (durationSec == null || durationSec < 1 || durationSec > 86400) {
          return 'Start or enter duration (> 0 sec)';
        }
        return null;
      case ExerciseType.timed:
        if (durationSec == null || durationSec < 1 || durationSec > 86400) {
          return 'Duration must be at least 1 second';
        }
        return null;
    }
  }

  /// Computes summary totals for a completed session.
  static SessionSummaryTotals computeSessionTotals({
    required int elapsedSec,
    required List<CompletedSetData> completedSets,
    required double? bodyWeightKg,
    required String workoutTypeName,
  }) {
    var volumeKg = 0.0;
    var distanceKm = 0.0;
    var prCount = 0;

    for (final s in completedSets) {
      if (s.isPersonalBest) prCount += 1;
      if (s.exerciseType == ExerciseType.strength ||
          s.exerciseType == ExerciseType.bodyweight) {
        final w = s.weightKg ?? 0.0;
        final r = s.reps ?? 0;
        if (w > 0 && r > 0) {
          volumeKg += w * r;
        }
      }
      if (s.exerciseType == ExerciseType.distance && s.distanceKm != null) {
        distanceKm += s.distanceKm!;
      }
    }

    final durationMin = (elapsedSec / 60.0).ceil().clamp(1, 1440);
    final met = CalorieEstimateService.metFor(
      workoutTypeName: workoutTypeName,
    );
    final calories = CalorieEstimateService.estimateCalories(
      bodyWeightKg: bodyWeightKg,
      durationMin: durationMin,
      met: met,
    );

    return SessionSummaryTotals(
      elapsedSec: elapsedSec,
      totalVolumeKg: (volumeKg * 10).round() / 10.0,
      setsCompleted: completedSets.length,
      totalDistanceKm: (distanceKm * 100).round() / 100.0,
      prCount: prCount,
      estimatedCalories: calories,
    );
  }

  static String formatMmSs(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final mins = safe ~/ 60;
    final secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}
