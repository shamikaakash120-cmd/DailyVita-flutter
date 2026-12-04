import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/habit_completion_model.dart';
import 'package:daily_vita/data/models/meal_model.dart';
import 'package:daily_vita/data/models/mood_entry_model.dart';
import 'package:daily_vita/data/models/sleep_log_model.dart';
import 'package:daily_vita/data/models/user_goal_model.dart';
import 'package:daily_vita/data/models/water_log_model.dart';
import 'package:daily_vita/data/models/workout_exercise_model.dart';
import 'package:daily_vita/data/models/workout_model.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('WorkoutModel and WorkoutExerciseModel round-trip Drift -> Map -> Drift',
      () async {
    final now = DateTime(2026, 12, 2, 10, 0);
    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w1',
        userId: 'u1',
        name: 'Push Day',
        type: WorkoutType.strength,
        durationMin: 45,
        performedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.workoutDao.insertExercise(
      WorkoutExercisesCompanion.insert(
        id: 'ex1',
        userId: 'u1',
        workoutId: 'w1',
        name: 'Bench Press',
        sets: const Value(4),
        reps: const Value(8),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final workoutRow = (await db.workoutDao.watchActiveWorkouts('u1').first).single;
    final workoutMap = WorkoutModel.fromDrift(workoutRow).toMap();
    expect(workoutMap['performedAt'], isA<Timestamp>());
    expect(workoutMap['type'], 'strength');

    final restoredWorkout = WorkoutModel.fromMap(workoutMap).toDrift();
    expect(restoredWorkout.id.value, 'w1');
    expect(restoredWorkout.name.value, 'Push Day');
    expect(restoredWorkout.type.value, WorkoutType.strength);
    expect(restoredWorkout.syncStatus.value, SyncStatus.synced);

    final exRow =
        (await db.workoutDao.watchExercisesForWorkout('u1', 'w1').first).single;
    final exMap = WorkoutExerciseModel.fromDrift(exRow).toMap();
    final restoredEx = WorkoutExerciseModel.fromMap(exMap).toDrift();
    expect(restoredEx.workoutId.value, 'w1');
    expect(restoredEx.name.value, 'Bench Press');
    expect(restoredEx.sets.value, 4);
  });

  test('MealModel round-trips Drift -> Map -> Drift with Timestamp and macros',
      () async {
    final now = DateTime(2026, 12, 2, 12, 30);
    await db.mealsDao.insertMeal(
      MealsCompanion.insert(
        id: 'm1',
        userId: 'u1',
        name: 'Grilled Salmon',
        mealType: MealType.lunch,
        calories: 520,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final mealRow = (await db.mealsDao.watchActiveMeals('u1').first).single;
    final mealMap = MealModel.fromDrift(mealRow).toMap();
    expect(mealMap['loggedAt'], isA<Timestamp>());
    expect(mealMap['mealType'], 'lunch');

    final restored = MealModel.fromMap(mealMap).toDrift();
    expect(restored.id.value, 'm1');
    expect(restored.calories.value, 520);
    expect(restored.mealType.value, MealType.lunch);
  });

  test('WaterLogModel, SleepLogModel, MoodEntryModel round-trip safely',
      () async {
    final now = DateTime(2026, 12, 2, 20, 0);
    await db.waterLogsDao.insertWaterLog(
      WaterLogsCompanion.insert(
        id: 'wl1',
        userId: 'u1',
        glasses: 6,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.sleepLogsDao.insertSleepLog(
      SleepLogsCompanion.insert(
        id: 'sl1',
        userId: 'u1',
        hours: 7.5,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.moodEntriesDao.insertMoodEntry(
      MoodEntriesCompanion.insert(
        id: 'me1',
        userId: 'u1',
        mood: 5,
        energy: 4,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final waterRow = (await db.waterLogsDao.watchWaterLogs('u1').first).single;
    final waterRestored =
        WaterLogModel.fromMap(WaterLogModel.fromDrift(waterRow).toMap())
            .toDrift();
    expect(waterRestored.glasses.value, 6);

    final sleepRow = (await db.sleepLogsDao.watchSleepLogs('u1').first).single;
    final sleepRestored =
        SleepLogModel.fromMap(SleepLogModel.fromDrift(sleepRow).toMap())
            .toDrift();
    expect(sleepRestored.hours.value, 7.5);

    final moodRow =
        (await db.moodEntriesDao.watchMoodEntries('u1').first).single;
    final moodRestored =
        MoodEntryModel.fromMap(MoodEntryModel.fromDrift(moodRow).toMap())
            .toDrift();
    expect(moodRestored.mood.value, 5);
    expect(moodRestored.energy.value, 4);
  });

  test('HabitCompletionModel and UserGoalModel handle round-trip and nulls',
      () async {
    final now = DateTime(2026, 12, 2, 8, 0);
    await db.habitsDao.insertHabitCompletion(
      HabitCompletionsCompanion.insert(
        id: 'hc1',
        userId: 'u1',
        habitKey: 'walk_10k',
        date: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.userGoalsDao.insertUserGoal(
      UserGoalsCompanion.insert(
        id: 'ug1',
        userId: 'u1',
        calorieGoal: 2100,
        waterGoal: 9,
        sleepGoal: 8.0,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final habitRow =
        (await db.habitsDao.watchHabitCompletions('u1').first).single;
    final habitRestored = HabitCompletionModel.fromMap(
      HabitCompletionModel.fromDrift(habitRow).toMap(),
    ).toDrift();
    expect(habitRestored.habitKey.value, 'walk_10k');

    final goalRow = (await db.userGoalsDao.watchUserGoal('u1').first)!;
    final goalRestored =
        UserGoalModel.fromMap(UserGoalModel.fromDrift(goalRow).toMap())
            .toDrift();
    expect(goalRestored.calorieGoal.value, 2100);
    expect(goalRestored.waterGoal.value, 9);

    // Null-handling safety check on partial remote map
    final partialGoal = UserGoalModel.fromMap({'id': 'ug2', 'userId': 'u1'});
    expect(partialGoal.calorieGoal, 2200);
    expect(partialGoal.waterGoal, 8);
    expect(partialGoal.sleepGoal, 8.0);
  });
}
