import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:drift/drift.dart';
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

  test('WorkoutDao filters by userId, isDeleted, name query, and WorkoutType',
      () async {
    final now = DateTime(2026, 12, 2, 9, 0);

    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w1',
        userId: 'user-1',
        name: 'Morning Run',
        type: WorkoutType.cardio,
        durationMin: 35,
        performedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w2',
        userId: 'user-1',
        name: 'Upper Body Strength',
        type: WorkoutType.strength,
        durationMin: 45,
        performedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w3',
        userId: 'user-2',
        name: 'Other User Run',
        type: WorkoutType.cardio,
        durationMin: 20,
        performedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final byName = await db.workoutDao
        .watchFilteredWorkouts('user-1', query: 'run')
        .first;
    expect(byName.map((w) => w.id), ['w1']);

    final byType = await db.workoutDao
        .watchFilteredWorkouts('user-1', type: WorkoutType.strength)
        .first;
    expect(byType.map((w) => w.id), ['w2']);
  });

  test('WorkoutDao supports update, softDelete, getPendingSync, and markSynced',
      () async {
    final now = DateTime(2026, 12, 2, 10, 0);

    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w-edit',
        userId: 'user-1',
        name: 'Core Circuit',
        type: WorkoutType.home,
        durationMin: 20,
        performedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await db.workoutDao.updateWorkout(
      WorkoutsCompanion(
        id: const Value('w-edit'),
        userId: const Value('user-1'),
        name: const Value('Core Circuit Pro'),
        type: const Value(WorkoutType.home),
        durationMin: const Value(30),
        performedAt: Value(now),
        createdAt: Value(now),
        updatedAt: Value(now.add(const Duration(minutes: 5))),
      ),
    );

    var pending = await db.workoutDao.getPendingSync('user-1');
    expect(pending.single.name, 'Core Circuit Pro');
    expect(pending.single.syncStatus, SyncStatus.pending);

    await db.workoutDao.markSynced('w-edit');
    pending = await db.workoutDao.getPendingSync('user-1');
    expect(pending, isEmpty);

    await db.workoutDao.softDeleteWorkout('w-edit');
    final active = await db.workoutDao.watchActiveWorkouts('user-1').first;
    expect(active, isEmpty);

    pending = await db.workoutDao.getPendingSync('user-1');
    expect(pending.single.isDeleted, isTrue);
  });

  test('MealsDao queries meals within day range and excludes soft-deleted rows',
      () async {
    final dayStart = DateTime(2026, 12, 2, 0, 0);
    final dayEnd = DateTime(2026, 12, 2, 23, 59, 59);
    final yesterday = DateTime(2026, 12, 1, 19, 0);

    await db.mealsDao.insertMeal(
      MealsCompanion.insert(
        id: 'm1',
        userId: 'user-1',
        name: 'Oatmeal Bowl',
        mealType: MealType.breakfast,
        calories: 380,
        loggedAt: DateTime(2026, 12, 2, 8, 30),
        createdAt: dayStart,
        updatedAt: dayStart,
      ),
    );
    await db.mealsDao.insertMeal(
      MealsCompanion.insert(
        id: 'm2',
        userId: 'user-1',
        name: 'Yesterday Dinner',
        mealType: MealType.dinner,
        calories: 650,
        loggedAt: yesterday,
        createdAt: yesterday,
        updatedAt: yesterday,
      ),
    );

    var todaysMeals = await db.mealsDao
        .watchMealsInRange('user-1', dayStart, dayEnd)
        .first;
    expect(todaysMeals.map((m) => m.id), ['m1']);

    await db.mealsDao.softDeleteMeal('m1');
    todaysMeals = await db.mealsDao
        .watchMealsInRange('user-1', dayStart, dayEnd)
        .first;
    expect(todaysMeals, isEmpty);
  });

  test('WaterLogsDao and SleepLogsDao support day-range queries and sync',
      () async {
    final dayStart = DateTime(2026, 12, 2, 0, 0);
    final dayEnd = DateTime(2026, 12, 2, 23, 59, 59);

    await db.waterLogsDao.insertWaterLog(
      WaterLogsCompanion.insert(
        id: 'water-1',
        userId: 'user-1',
        glasses: 4,
        loggedAt: DateTime(2026, 12, 2, 11, 0),
        createdAt: dayStart,
        updatedAt: dayStart,
      ),
    );
    await db.sleepLogsDao.insertSleepLog(
      SleepLogsCompanion.insert(
        id: 'sleep-1',
        userId: 'user-1',
        hours: 7.5,
        loggedAt: DateTime(2026, 12, 2, 7, 0),
        createdAt: dayStart,
        updatedAt: dayStart,
      ),
    );

    final water = await db.waterLogsDao
        .watchWaterLogsInRange('user-1', dayStart, dayEnd)
        .first;
    final sleep = await db.sleepLogsDao
        .watchSleepLogsInRange('user-1', dayStart, dayEnd)
        .first;

    expect(water.single.glasses, 4);
    expect(sleep.single.hours, 7.5);

    await db.waterLogsDao.markSynced('water-1');
    await db.sleepLogsDao.markSynced('sleep-1');
    expect(await db.waterLogsDao.getPendingSync('user-1'), isEmpty);
    expect(await db.sleepLogsDao.getPendingSync('user-1'), isEmpty);
  });

  test('MoodEntriesDao, HabitsDao, and UserGoalsDao manage daily records',
      () async {
    final dayStart = DateTime(2026, 12, 2, 0, 0);
    final dayEnd = DateTime(2026, 12, 2, 23, 59, 59);

    await db.moodEntriesDao.insertMoodEntry(
      MoodEntriesCompanion.insert(
        id: 'mood-1',
        userId: 'user-1',
        mood: 4,
        energy: 5,
        note: const Value('Felt energized after workout'),
        loggedAt: DateTime(2026, 12, 2, 12, 0),
        createdAt: dayStart,
        updatedAt: dayStart,
      ),
    );
    await db.habitsDao.insertHabitCompletion(
      HabitCompletionsCompanion.insert(
        id: 'habit-1',
        userId: 'user-1',
        habitKey: 'meditate_10m',
        date: DateTime(2026, 12, 2, 7, 30),
        createdAt: dayStart,
        updatedAt: dayStart,
      ),
    );
    await db.userGoalsDao.insertUserGoal(
      UserGoalsCompanion.insert(
        id: 'goal-1',
        userId: 'user-1',
        calorieGoal: 2200,
        waterGoal: 8,
        sleepGoal: 8.0,
        createdAt: dayStart,
        updatedAt: dayStart,
      ),
    );

    final moods = await db.moodEntriesDao
        .watchMoodEntriesInRange('user-1', dayStart, dayEnd)
        .first;
    final habits = await db.habitsDao
        .watchHabitCompletionsInRange('user-1', dayStart, dayEnd)
        .first;
    final goal = await db.userGoalsDao.watchUserGoal('user-1').first;

    expect(moods.single.mood, 4);
    expect(habits.single.habitKey, 'meditate_10m');
    expect(goal?.calorieGoal, 2200);
  });
}
