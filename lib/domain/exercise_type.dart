import '../core/utils/units_formatter.dart';

/// Supported exercise logging models.
enum ExerciseType {
  strength('Strength', 'Sets, reps, and external weight'),
  bodyweight('Bodyweight', 'Sets, reps, and optional added weight'),
  distance('Distance', 'Distance, duration, and auto-calculated pace'),
  timed('Timed', 'Duration and optional timed holds');

  const ExerciseType(this.label, this.hint);

  final String label;
  final String hint;

  /// Fields required for this exercise type.
  List<String> get requiredFields => switch (this) {
        ExerciseType.strength => const ['name', 'sets', 'reps', 'weightKg'],
        ExerciseType.bodyweight => const ['name', 'sets', 'reps'],
        ExerciseType.distance => const ['name', 'distanceKm', 'durationMin'],
        ExerciseType.timed => const ['name', 'durationMin'],
      };

  /// Fields optional for this exercise type.
  List<String> get optionalFields => switch (this) {
        ExerciseType.strength => const <String>[],
        ExerciseType.bodyweight => const ['addedWeightKg'],
        ExerciseType.distance => const <String>[],
        ExerciseType.timed => const ['sets', 'holdSeconds'],
      };

  /// Fields hidden in the form for this exercise type.
  List<String> get hiddenFields => switch (this) {
        ExerciseType.strength => const [
            'distanceKm',
            'durationMin',
            'holdSeconds',
            'addedWeightKg',
          ],
        ExerciseType.bodyweight => const [
            'weightKg',
            'distanceKm',
            'durationMin',
            'holdSeconds',
          ],
        ExerciseType.distance => const [
            'sets',
            'reps',
            'weightKg',
            'holdSeconds',
            'addedWeightKg',
          ],
        ExerciseType.timed => const [
            'reps',
            'weightKg',
            'distanceKm',
            'addedWeightKg',
          ],
      };
}

/// Pure-Dart exercise calculations, validation, and display summaries.
class ExerciseMetrics {
  const ExerciseMetrics._();

  static const double maxWeightKg = 500.0;
  static const double maxAddedWeightKg = 200.0;
  static const double minDistanceKm = 0.1;
  static const double maxDistanceKm = 500.0;
  static const double maxDistanceDurationMin = 1440.0;
  static const double maxTimedDurationMin = 600.0;

  /// Returns pace in minutes per km, or `null` if distance/duration <= 0.
  static double? paceMinPerKm(double distanceKm, double durationMin) {
    if (distanceKm <= 0 || durationMin <= 0) return null;
    return durationMin / distanceKm;
  }

  /// Returns speed in km/h, or `null` if distance/duration <= 0.
  static double? speedKmPerHour(double distanceKm, double durationMin) {
    if (distanceKm <= 0 || durationMin <= 0) return null;
    return distanceKm / (durationMin / 60.0);
  }

  /// Formats pace as `M:SS /km` or `M:SS /mi`, or empty string when invalid.
  static String formatPace(
    double distanceKm,
    double durationMin, {
    DistanceUnit unit = DistanceUnit.km,
  }) {
    if (distanceKm <= 0 || durationMin <= 0) return '';
    final displayDistance = unit == DistanceUnit.km
        ? distanceKm
        : distanceKm * UnitsFormatter.kmToMiFactor;
    if (displayDistance <= 0) return '';
    final totalSeconds = ((durationMin * 60.0) / displayDistance).round();
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    final secsStr = secs.toString().padLeft(2, '0');
    return '$mins:$secsStr /${unit.label}';
  }

  /// Formats a human-readable summary line for any [ExerciseType].
  static String formatSummary({
    required ExerciseType type,
    int sets = 0,
    int reps = 0,
    double weightKg = 0.0,
    double? addedWeightKg,
    double? distanceKm,
    double? durationMin,
    int? holdSeconds,
    WeightUnit weightUnit = WeightUnit.kg,
    DistanceUnit distanceUnit = DistanceUnit.km,
  }) {
    switch (type) {
      case ExerciseType.strength:
        final weightText = UnitsFormatter.formatWeight(weightKg, weightUnit);
        return '$sets sets x $reps reps, $weightText';
      case ExerciseType.bodyweight:
        final added = addedWeightKg ?? 0.0;
        if (added <= 0) {
          return '$sets sets x $reps reps, Bodyweight';
        }
        final addedText = UnitsFormatter.formatWeight(added, weightUnit);
        return '$sets sets x $reps reps, Bodyweight + $addedText';
      case ExerciseType.distance:
        final dist = distanceKm ?? 0.0;
        final dur = durationMin ?? 0.0;
        final distText = UnitsFormatter.formatDistanceDecimal(dist, distanceUnit);
        final durText = _formatDurationMinutes(dur);
        final paceText = formatPace(dist, dur, unit: distanceUnit);
        if (paceText.isEmpty) {
          return '$distText in $durText';
        }
        return '$distText in $durText, $paceText';
      case ExerciseType.timed:
        final holds = holdSeconds ?? 0;
        if (sets > 0 && holds > 0) {
          return '$sets x $holds s hold';
        }
        final dur = durationMin ?? 0.0;
        return _formatDurationMinutes(dur);
    }
  }

  static String _formatDurationMinutes(double durationMin) {
    if (durationMin <= 0) return '0 min';
    if (durationMin == durationMin.roundToDouble()) {
      return '${durationMin.round()} min';
    }
    return '${durationMin.toStringAsFixed(1)} min';
  }

  /// Pure validation for an exercise's numeric fields according to [type].
  static String? validate({
    required ExerciseType type,
    int? sets,
    int? reps,
    double? weightKg,
    double? addedWeightKg,
    double? distanceKm,
    double? durationMin,
    int? holdSeconds,
  }) {
    switch (type) {
      case ExerciseType.strength:
        if (sets == null || sets < 1 || sets > 20) {
          return 'Sets must be between 1 and 20';
        }
        if (reps == null || reps < 1 || reps > 100) {
          return 'Reps must be between 1 and 100';
        }
        if (weightKg == null || weightKg < 0 || weightKg > maxWeightKg) {
          return 'Weight must be between 0 and 500 kg';
        }
        return null;
      case ExerciseType.bodyweight:
        if (sets == null || sets < 1 || sets > 20) {
          return 'Sets must be between 1 and 20';
        }
        if (reps == null || reps < 1 || reps > 200) {
          return 'Reps must be between 1 and 200';
        }
        if (addedWeightKg != null &&
            (addedWeightKg < 0 || addedWeightKg > maxAddedWeightKg)) {
          return 'Added weight must be between 0 and 200 kg';
        }
        return null;
      case ExerciseType.distance:
        if (distanceKm == null ||
            distanceKm < minDistanceKm ||
            distanceKm > maxDistanceKm) {
          return 'Distance must be between 0.1 and 500 km';
        }
        if (durationMin == null ||
            durationMin < 1 ||
            durationMin > maxDistanceDurationMin) {
          return 'Duration must be between 1 and 1440 min';
        }
        return null;
      case ExerciseType.timed:
        if (durationMin == null ||
            durationMin < 1 ||
            durationMin > maxTimedDurationMin) {
          return 'Duration must be between 1 and 600 min';
        }
        if (holdSeconds != null && (holdSeconds < 0 || holdSeconds > 3600)) {
          return 'Hold seconds must be between 0 and 3600';
        }
        if (sets != null && (sets < 0 || sets > 50)) {
          return 'Holds count must be between 0 and 50';
        }
        return null;
    }
  }
}

/// Pure-Dart MET-based calorie burn estimator.
class CalorieEstimateService {
  const CalorieEstimateService._();

  /// Returns an approximate MET value from exercise/workout name or type.
  static double metFor({
    String? name,
    ExerciseType? exerciseType,
    String? workoutTypeName,
  }) {
    final lower = (name ?? '').toLowerCase();
    if (lower.contains('run') || lower.contains('jog')) return 9.8;
    if (lower.contains('cycl') || lower.contains('bike')) return 7.5;
    if (lower.contains('walk') || lower.contains('hik')) return 3.5;
    if (lower.contains('swim')) return 8.0;
    if (lower.contains('row')) return 7.0;
    if (lower.contains('yoga')) return 2.5;
    if (lower.contains('stretch') ||
        lower.contains('foam') ||
        lower.contains('breath') ||
        lower.contains('meditat') ||
        lower.contains('pose')) {
      return 2.3;
    }

    if (exerciseType != null) {
      return switch (exerciseType) {
        ExerciseType.strength => 5.0,
        ExerciseType.bodyweight => 6.0,
        ExerciseType.distance => 7.5,
        ExerciseType.timed => 2.5,
      };
    }

    return switch (workoutTypeName) {
      'cardio' => 7.5,
      'bodyweight' || 'home' => 6.0,
      'yogaAndMobility' => 2.5,
      'recovery' => 2.3,
      _ => 5.0,
    };
  }

  /// Estimates calories burned (`MET * bodyWeightKg * hours`), or `null` if bodyWeightKg is unset.
  static int? estimateCalories({
    required double? bodyWeightKg,
    required int durationMin,
    required double met,
  }) {
    if (bodyWeightKg == null || bodyWeightKg <= 0 || durationMin <= 0 || met <= 0) {
      return null;
    }
    return (met * bodyWeightKg * (durationMin / 60.0)).round();
  }
}
