import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/domain/exercise_type.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppDatabase schema migrations', () {
    test('full chain v1 -> v7 preserves existing data and applies safe defaults',
        () async {
      final rawDb = sqlite3.sqlite3.openInMemory();
      rawDb.execute('''
        CREATE TABLE workouts (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          duration_min INTEGER NOT NULL,
          notes TEXT,
          performed_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE workout_exercises (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          workout_id TEXT NOT NULL,
          name TEXT NOT NULL,
          sets INTEGER NOT NULL DEFAULT 0,
          reps INTEGER NOT NULL DEFAULT 0,
          weight_kg REAL NOT NULL DEFAULT 0,
          order_index INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE meals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          name TEXT NOT NULL,
          meal_type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          protein_g REAL NOT NULL DEFAULT 0,
          carbs_g REAL NOT NULL DEFAULT 0,
          fat_g REAL NOT NULL DEFAULT 0,
          notes TEXT,
          logged_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE water_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          glasses INTEGER NOT NULL,
          logged_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE sleep_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          hours REAL NOT NULL,
          logged_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE mood_entries (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          mood INTEGER NOT NULL,
          energy INTEGER NOT NULL,
          note TEXT,
          logged_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE habit_completions (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          habit_key TEXT NOT NULL,
          date INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE user_goals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          calorie_goal INTEGER NOT NULL,
          water_goal INTEGER NOT NULL,
          sleep_goal REAL NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );

        INSERT INTO workouts (id, user_id, name, type, duration_min, performed_at, created_at, updated_at)
        VALUES ('w-v1', 'u1', 'V1 Workout', 'strength', 40, 1733300000, 1733300000, 1733300000);
        INSERT INTO workout_exercises (id, user_id, workout_id, name, sets, reps, weight_kg, order_index, created_at, updated_at)
        VALUES ('ex-v1', 'u1', 'w-v1', 'Bench Press', 3, 10, 60, 0, 1733300000, 1733300000);
        INSERT INTO meals (id, user_id, name, meal_type, calories, logged_at, created_at, updated_at)
        VALUES ('m-v1', 'u1', 'V1 Meal', 'lunch', 500, 1733300000, 1733300000, 1733300000);
        INSERT INTO user_goals (id, user_id, calorie_goal, water_goal, sleep_goal, created_at, updated_at)
        VALUES ('g-v1', 'u1', 2100, 8, 8.0, 1733300000, 1733300000);

        PRAGMA user_version = 1;
      ''');

      final db = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(db.close);

      final workouts = await db.workoutDao.watchActiveWorkouts('u1').first;
      expect(workouts, hasLength(1));
      expect(workouts.first.name, 'V1 Workout');
      expect(workouts.first.isRoutine, isFalse);

      final exercises =
          await db.workoutDao.watchExercisesForWorkout('u1', 'w-v1').first;
      expect(exercises, hasLength(1));
      expect(exercises.first.exerciseType, ExerciseType.strength);

      final meals = await db.mealsDao.watchActiveMeals('u1').first;
      expect(meals, hasLength(1));
      expect(meals.first.name, 'V1 Meal');
      expect(meals.first.quantityAmount, isNull);

      final goals = await db.userGoalsDao.watchUserGoal('u1').first;
      expect(goals, isNotNull);
      expect(goals!.calorieGoal, 2100);
      expect(goals.onboardingDone, isFalse);

      // Verify new tables exist and are queryable
      expect(await db.bodyMetricsDao.watchAll('u1').first, isEmpty);
      expect(await db.setLogsDao.watchForWorkout('u1', 'w-v1').first, isEmpty);
      expect(await db.weeklyPlanDao.watchPlan('u1').first, isEmpty);
      expect(
        await db.plannedMealsDao
            .getPlannedMealsInRange('u1', DateTime(2020), DateTime(2030)),
        isEmpty,
      );
      expect(await db.customFoodsDao.getActiveCustomFoods('u1'), isEmpty);
    });
  });
}
