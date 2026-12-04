import 'package:drift/drift.dart';

import '../../domain/entities/sync_metadata.dart';
import '../../domain/exercise_type.dart';
import '../../domain/goal_calculator.dart';
import '../../domain/meal_nutrition_scaler.dart';

/// Supported workout categories.
enum WorkoutType {
  strength,
  cardio,
  bodyweight,
  yogaAndMobility,
  recovery,
  home,
}

/// Supported meal slots.
enum MealType {
  breakfast,
  lunch,
  dinner,
  snack,
}

/// Lifecycle status of a [PlannedMeal].
enum PlannedMealStatus {
  planned,
  logged,
}

/// Offline-first sync columns included on every local table.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  TextColumn get syncStatus =>
      textEnum<SyncStatus>().withDefault(Constant(SyncStatus.pending.name))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Workouts table. Reused for reusable routines via [isRoutine] = true
/// so routines share the exact same [WorkoutExercises] child structure.
class Workouts extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get type => textEnum<WorkoutType>()();
  IntColumn get durationMin => integer()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get performedAt => dateTime()();
  BoolColumn get isRoutine => boolean().withDefault(const Constant(false))();
}

class WorkoutExercises extends Table with SyncColumns {
  TextColumn get workoutId => text()();
  TextColumn get name => text()();
  TextColumn get exerciseType => textEnum<ExerciseType>()
      .withDefault(Constant(ExerciseType.strength.name))();
  IntColumn get sets => integer().withDefault(const Constant(0))();
  IntColumn get reps => integer().withDefault(const Constant(0))();
  RealColumn get weightKg => real().withDefault(const Constant(0))();
  RealColumn get distanceKm => real().nullable()();
  RealColumn get durationMin => real().nullable()();
  IntColumn get holdSeconds => integer().nullable()();
  RealColumn get addedWeightKg => real().nullable()();
  IntColumn get orderIndex => integer().withDefault(const Constant(0))();
}

class Meals extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get mealType => textEnum<MealType>()();
  IntColumn get calories => integer()();
  RealColumn get proteinG => real().withDefault(const Constant(0))();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  RealColumn get fatG => real().withDefault(const Constant(0))();
  RealColumn get quantityAmount => real().nullable()();
  TextColumn get quantityUnit => textEnum<MealQuantityUnit>().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get loggedAt => dateTime()();
}

class WaterLogs extends Table with SyncColumns {
  IntColumn get glasses => integer()();
  DateTimeColumn get loggedAt => dateTime()();
}

class SleepLogs extends Table with SyncColumns {
  RealColumn get hours => real()();
  DateTimeColumn get loggedAt => dateTime()();
}

class MoodEntries extends Table with SyncColumns {
  IntColumn get mood => integer()();
  IntColumn get energy => integer()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get loggedAt => dateTime()();
}

class HabitCompletions extends Table with SyncColumns {
  TextColumn get habitKey => text()();
  DateTimeColumn get date => dateTime()();
}

class UserGoals extends Table with SyncColumns {
  IntColumn get calorieGoal => integer()();
  IntColumn get waterGoal => integer()();
  RealColumn get sleepGoal => real()();
  RealColumn get bodyWeightKg => real().nullable()();
  IntColumn get proteinGoalG => integer().nullable()();
  IntColumn get carbsGoalG => integer().nullable()();
  IntColumn get fatGoalG => integer().nullable()();
  TextColumn get sex => textEnum<UserSex>().nullable()();
  IntColumn get birthYear => integer().nullable()();
  RealColumn get heightCm => real().nullable()();
  TextColumn get activityLevel => textEnum<ActivityLevel>().nullable()();
  TextColumn get goalType => textEnum<GoalType>().nullable()();
  BoolColumn get onboardingDone =>
      boolean().withDefault(const Constant(false))();
}

class BodyMetrics extends Table with SyncColumns {
  RealColumn get weightKg => real()();
  DateTimeColumn get loggedAt => dateTime()();
}

class SetLogs extends Table with SyncColumns {
  TextColumn get workoutId => text()();
  TextColumn get exerciseId => text()();
  IntColumn get setIndex => integer()();
  IntColumn get reps => integer().nullable()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get durationSec => integer().nullable()();
  RealColumn get distanceKm => real().nullable()();
  BoolColumn get isPersonalBest =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime()();
}

/// Weekly training plan mapping dayOfWeek (1=Mon..7=Sun) to a routineId
/// (null routineId represents an intentional rest day).
class WeeklyPlans extends Table with SyncColumns {
  IntColumn get dayOfWeek => integer()();
  TextColumn get routineId => text().nullable()();
}

/// Planned meals for a specific date and meal slot.
class PlannedMeals extends Table with SyncColumns {
  DateTimeColumn get plannedDate => dateTime()();
  TextColumn get mealType => textEnum<MealType>()();
  TextColumn get name => text()();
  RealColumn get quantityAmount => real().nullable()();
  TextColumn get quantityUnit => textEnum<MealQuantityUnit>().nullable()();
  IntColumn get calories => integer()();
  RealColumn get proteinG => real().withDefault(const Constant(0))();
  RealColumn get carbsG => real().withDefault(const Constant(0))();
  RealColumn get fatG => real().withDefault(const Constant(0))();
  TextColumn get status => textEnum<PlannedMealStatus>()
      .withDefault(Constant(PlannedMealStatus.planned.name))();
  TextColumn get loggedMealId => text().nullable()();
}

/// User-defined custom foods with per-100 g/ml (or per serving) nutrition
/// and favorite flag for quick meal logging & planning.
class CustomFoods extends Table with SyncColumns {
  TextColumn get name => text()();
  RealColumn get caloriesPer100 => real()();
  RealColumn get proteinPer100 => real().withDefault(const Constant(0))();
  RealColumn get carbsPer100 => real().withDefault(const Constant(0))();
  RealColumn get fatPer100 => real().withDefault(const Constant(0))();
  RealColumn get defaultAmount => real()();
  TextColumn get unit => textEnum<MealQuantityUnit>()
      .withDefault(Constant(MealQuantityUnit.g.name))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
}
