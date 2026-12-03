import '../../data/local/tables.dart';
import '../../domain/exercise_type.dart';

/// Pre-filled exercise entry inside a [WorkoutTemplate].
class TemplateExercise {
  const TemplateExercise({
    required this.name,
    required this.type,
    this.sets = 0,
    this.reps = 0,
    this.weightKg = 0.0,
    this.addedWeightKg,
    this.distanceKm,
    this.durationMin,
    this.holdSeconds,
  });

  final String name;
  final ExerciseType type;
  final int sets;
  final int reps;
  final double weightKg;
  final double? addedWeightKg;
  final double? distanceKm;
  final double? durationMin;
  final int? holdSeconds;
}

/// Ready-made evening workout template.
class WorkoutTemplate {
  const WorkoutTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.estimatedDurationMin,
    required this.exercises,
  });

  final String id;
  final String title;
  final String description;
  final WorkoutType type;
  final int estimatedDurationMin;
  final List<TemplateExercise> exercises;
}

/// Built-in evening workout templates for quick logging.
class WorkoutTemplates {
  const WorkoutTemplates._();

  static const List<WorkoutTemplate> all = <WorkoutTemplate>[
    WorkoutTemplate(
      id: 'evening_fat_burn',
      title: 'Evening Fat Burn',
      description: 'Low-impact cardio circuit with brisk jog & bodyweight moves.',
      type: WorkoutType.cardio,
      estimatedDurationMin: 25,
      exercises: [
        TemplateExercise(
          name: 'Jogging',
          type: ExerciseType.distance,
          distanceKm: 2.0,
          durationMin: 15,
        ),
        TemplateExercise(
          name: 'Mountain Climbers',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 20,
        ),
        TemplateExercise(
          name: 'Squats',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 15,
        ),
        TemplateExercise(
          name: 'Glute Bridge',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 15,
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'evening_strength_light',
      title: 'Evening Strength (Full Body Light)',
      description: 'Balanced bodyweight circuit for upper, lower, and core.',
      type: WorkoutType.bodyweight,
      estimatedDurationMin: 25,
      exercises: [
        TemplateExercise(
          name: 'Squats',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 15,
        ),
        TemplateExercise(
          name: 'Lunges',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 12,
        ),
        TemplateExercise(
          name: 'Push-ups',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 12,
        ),
        TemplateExercise(
          name: 'Glute Bridge',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 15,
        ),
        TemplateExercise(
          name: 'Bird-dog',
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 12,
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'evening_yoga',
      title: 'Evening Yoga',
      description: 'Gentle flow, child’s pose, and evening stretching.',
      type: WorkoutType.yogaAndMobility,
      estimatedDurationMin: 30,
      exercises: [
        TemplateExercise(
          name: 'Yoga Flow',
          type: ExerciseType.timed,
          durationMin: 15,
        ),
        TemplateExercise(
          name: "Child's Pose",
          type: ExerciseType.timed,
          durationMin: 5,
        ),
        TemplateExercise(
          name: 'Stretching',
          type: ExerciseType.timed,
          durationMin: 10,
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'active_recovery',
      title: 'Active Recovery',
      description: 'Easy walk paired with foam rolling and calm breathing.',
      type: WorkoutType.recovery,
      estimatedDurationMin: 35,
      exercises: [
        TemplateExercise(
          name: 'Walking',
          type: ExerciseType.distance,
          distanceKm: 2.0,
          durationMin: 20,
        ),
        TemplateExercise(
          name: 'Foam Rolling',
          type: ExerciseType.timed,
          durationMin: 10,
        ),
        TemplateExercise(
          name: 'Breathing Exercise',
          type: ExerciseType.timed,
          durationMin: 5,
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'bedtime_wind_down',
      title: 'Bedtime Wind-Down',
      description: 'Low-intensity mobility and breathing to relax before sleep.',
      type: WorkoutType.recovery,
      estimatedDurationMin: 20,
      exercises: [
        TemplateExercise(
          name: 'Stretching',
          type: ExerciseType.timed,
          durationMin: 8,
        ),
        TemplateExercise(
          name: "Child's Pose",
          type: ExerciseType.timed,
          durationMin: 4,
        ),
        TemplateExercise(
          name: 'Bird-dog',
          type: ExerciseType.bodyweight,
          sets: 2,
          reps: 10,
        ),
        TemplateExercise(
          name: 'Breathing Exercise',
          type: ExerciseType.timed,
          durationMin: 5,
        ),
      ],
    ),
    WorkoutTemplate(
      id: 'evening_run',
      title: 'Evening Run',
      description: 'Classic 5 km evening run with pace tracking.',
      type: WorkoutType.cardio,
      estimatedDurationMin: 30,
      exercises: [
        TemplateExercise(
          name: 'Running',
          type: ExerciseType.distance,
          distanceKm: 5.0,
          durationMin: 30,
        ),
      ],
    ),
  ];
}
