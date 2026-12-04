import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/app_logger.dart';
import '../../domain/entities/sync_metadata.dart';
import '../../domain/exercise_type.dart';
import '../../domain/goal_calculator.dart';
import '../../domain/meal_nutrition_scaler.dart';
import 'daos/body_metrics_dao.dart';
import 'daos/custom_foods_dao.dart';
import 'daos/habits_dao.dart';
import 'daos/meals_dao.dart';
import 'daos/mood_entries_dao.dart';
import 'daos/planned_meals_dao.dart';
import 'daos/set_logs_dao.dart';
import 'daos/sleep_logs_dao.dart';
import 'daos/user_goals_dao.dart';
import 'daos/water_logs_dao.dart';
import 'daos/weekly_plan_dao.dart';
import 'daos/workout_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Primary offline-first SQLite database powered by Drift.
@DriftDatabase(
  tables: [
    Workouts,
    WorkoutExercises,
    Meals,
    WaterLogs,
    SleepLogs,
    MoodEntries,
    HabitCompletions,
    UserGoals,
    BodyMetrics,
    SetLogs,
    WeeklyPlans,
    PlannedMeals,
    CustomFoods,
  ],
  daos: [
    WorkoutDao,
    MealsDao,
    WaterLogsDao,
    SleepLogsDao,
    MoodEntriesDao,
    HabitsDao,
    UserGoalsDao,
    BodyMetricsDao,
    SetLogsDao,
    WeeklyPlanDao,
    PlannedMealsDao,
    CustomFoodsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      try {
        if (from < 2) {
          await m.addColumn(workoutExercises, workoutExercises.exerciseType);
          await m.addColumn(workoutExercises, workoutExercises.distanceKm);
          await m.addColumn(workoutExercises, workoutExercises.durationMin);
          await m.addColumn(workoutExercises, workoutExercises.holdSeconds);
          await m.addColumn(workoutExercises, workoutExercises.addedWeightKg);
          await m.addColumn(userGoals, userGoals.bodyWeightKg);
          await customStatement(
            "UPDATE workout_exercises SET exercise_type = 'strength' "
            "WHERE exercise_type IS NULL OR exercise_type = ''",
          );
        }
        if (from < 3) {
          await m.addColumn(meals, meals.quantityAmount);
          await m.addColumn(meals, meals.quantityUnit);
        }
        if (from < 4) {
          await m.addColumn(userGoals, userGoals.proteinGoalG);
          await m.addColumn(userGoals, userGoals.carbsGoalG);
          await m.addColumn(userGoals, userGoals.fatGoalG);
          await m.addColumn(userGoals, userGoals.sex);
          await m.addColumn(userGoals, userGoals.birthYear);
          await m.addColumn(userGoals, userGoals.heightCm);
          await m.addColumn(userGoals, userGoals.activityLevel);
          await m.addColumn(userGoals, userGoals.goalType);
          await m.addColumn(userGoals, userGoals.onboardingDone);
          await m.createTable(bodyMetrics);
        }
        if (from < 5) {
          await m.createTable(setLogs);
        }
        if (from < 6) {
          await m.addColumn(workouts, workouts.isRoutine);
          await m.createTable(weeklyPlans);
        }
        if (from < 7) {
          await m.createTable(plannedMeals);
          await m.createTable(customFoods);
        }
      } catch (error, stack) {
        AppLogger.instance.error(
          'AppDatabase',
          'Migration failed from v$from to v$to',
          error,
          stack,
        );
        throw StorageFailure(
          'Could not upgrade local database safely. Please restart the app.',
          error,
          'Migration v$from -> v$to',
        );
      }
    },
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, AppConstants.localDbName));
    return NativeDatabase.createInBackground(file);
  });
}
