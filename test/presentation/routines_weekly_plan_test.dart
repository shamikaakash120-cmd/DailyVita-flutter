import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/daos/weekly_plan_dao.dart';
import 'package:daily_vita/data/local/daos/workout_dao.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/weekly_plan_model.dart';
import 'package:daily_vita/data/models/workout_model.dart';
import 'package:daily_vita/data/repositories/plan_repository.dart';
import 'package:daily_vita/data/repositories/routine_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/domain/weekly_plan_resolver.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_screen.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_view_model.dart';
import 'package:daily_vita/presentation/workouts/weekly_plan_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_list_view_model.dart';
import 'package:daily_vita/presentation/workouts/workouts_screen.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:daily_vita/providers/wellness_providers.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WeeklyPlanResolver & models unit tests', () {
    final baseTime = DateTime(2026, 12, 4, 9, 0); // Friday (weekday == 5)

    Workout makeRoutine(String id, String name) => Workout(
          id: id,
          userId: 'u1',
          name: name,
          type: WorkoutType.strength,
          durationMin: 45,
          notes: null,
          performedAt: baseTime,
          isRoutine: true,
          createdAt: baseTime,
          updatedAt: baseTime,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        );

    test('resolves weekday routine, rest day, no plan, and yesterday missed nudge',
        () {
      final push = makeRoutine('r-push', 'Push Day');
      final pull = makeRoutine('r-pull', 'Pull Day');

      final plans = [
        WeeklyPlan(
          id: 'p-thu',
          userId: 'u1',
          dayOfWeek: DateTime.thursday,
          routineId: 'r-pull',
          createdAt: baseTime,
          updatedAt: baseTime,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
        WeeklyPlan(
          id: 'p-fri',
          userId: 'u1',
          dayOfWeek: DateTime.friday,
          routineId: 'r-push',
          createdAt: baseTime,
          updatedAt: baseTime,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
        WeeklyPlan(
          id: 'p-sat',
          userId: 'u1',
          dayOfWeek: DateTime.saturday,
          routineId: null,
          createdAt: baseTime,
          updatedAt: baseTime,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
      ];

      expect(WeeklyPlanResolver.plannedWorkoutCount(plans), 2);

      // Friday -> planned Push Day, and Thursday Pull Day missed
      final fridayRes = WeeklyPlanResolver.resolveForDate(
        now: baseTime,
        plans: plans,
        routines: [push, pull],
        loggedWorkouts: const [],
      );
      expect(fridayRes.kind, TodayPlanKind.plannedRoutine);
      expect(fridayRes.routine?.id, 'r-push');
      expect(fridayRes.yesterdayMissedRoutine?.id, 'r-pull');

      // Saturday -> rest day
      final saturdayRes = WeeklyPlanResolver.resolveForDate(
        now: baseTime.add(const Duration(days: 1)),
        plans: plans,
        routines: [push, pull],
        loggedWorkouts: const [],
      );
      expect(saturdayRes.kind, TodayPlanKind.restDay);

      // Sunday -> no plan
      final sundayRes = WeeklyPlanResolver.resolveForDate(
        now: baseTime.add(const Duration(days: 2)),
        plans: plans,
        routines: [push, pull],
        loggedWorkouts: const [],
      );
      expect(sundayRes.kind, TodayPlanKind.noPlan);
    });

    test('WeeklyPlanModel & WorkoutModel round-trip isRoutine and nullable routineId',
        () {
      final plan = WeeklyPlanModel(
        id: 'p1',
        userId: 'u1',
        dayOfWeek: 1,
        routineId: null,
        createdAt: baseTime,
        updatedAt: baseTime,
      );
      final decodedPlan = WeeklyPlanModel.fromMap(plan.toMap());
      expect(decodedPlan.dayOfWeek, 1);
      expect(decodedPlan.routineId, isNull);

      final legacyWorkout = WorkoutModel.fromMap({
        'id': 'w1',
        'userId': 'u1',
        'name': 'Run',
        'type': 'cardio',
        'durationMin': 30,
        'performedAt': baseTime.toIso8601String(),
        'createdAt': baseTime.toIso8601String(),
        'updatedAt': baseTime.toIso8601String(),
      });
      expect(legacyWorkout.isRoutine, isFalse);
    });

    test('duplicates routine and exercises cleanly', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = RoutineRepository(
        WorkoutDao(db),
        weeklyPlanDao: WeeklyPlanDao(db),
      );

      final wId = 'w-orig';
      await db.workoutDao.insertWorkout(
        WorkoutsCompanion.insert(
          id: wId,
          userId: 'u1',
          name: 'Upper Body',
          type: WorkoutType.strength,
          durationMin: 40,
          performedAt: baseTime,
          isRoutine: const Value(true),
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
      );
      await db.workoutDao.insertExercise(
        WorkoutExercisesCompanion.insert(
          id: 'ex1',
          userId: 'u1',
          workoutId: wId,
          name: 'Bench Press',
          sets: const Value(3),
          reps: const Value(10),
          weightKg: const Value(60),
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
      );

      final routine = await db.workoutDao.getById(wId);
      final exercises = await repo.getExercises('u1', wId);
      final dupRes = await repo.duplicateRoutine(routine!, exercises);
      expect(dupRes.isSuccess, isTrue);

      final routines = await repo.watchRoutines('u1').first;
      expect(routines.length, 2);
      expect(routines.any((r) => r.name == 'Upper Body (Copy)'), isTrue);
      final copy = routines.firstWhere((r) => r.name == 'Upper Body (Copy)');
      final copyEx = await repo.getExercises('u1', copy.id);
      expect(copyEx.length, 1);
      expect(copyEx.first.name, 'Bench Press');
    });

    test('migrates v5 database to v6 preserving workouts and creating weekly_plans',
        () async {
      final rawDb = sqlite3.sqlite3.openInMemory();
      rawDb.execute('''
        CREATE TABLE workouts (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          duration_min INTEGER NOT NULL,
          notes TEXT,
          performed_at INTEGER NOT NULL
        );
        CREATE TABLE workout_exercises (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          workout_id TEXT NOT NULL,
          name TEXT NOT NULL,
          exercise_type TEXT NOT NULL DEFAULT 'strength',
          sets INTEGER NOT NULL DEFAULT 0,
          reps INTEGER NOT NULL DEFAULT 0,
          weight_kg REAL NOT NULL DEFAULT 0,
          distance_km REAL,
          duration_min REAL,
          hold_seconds INTEGER,
          added_weight_kg REAL,
          order_index INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE meals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          name TEXT NOT NULL,
          meal_type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          protein_g REAL NOT NULL DEFAULT 0,
          carbs_g REAL NOT NULL DEFAULT 0,
          fat_g REAL NOT NULL DEFAULT 0,
          quantity_amount REAL,
          quantity_unit TEXT,
          notes TEXT,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE water_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          glasses INTEGER NOT NULL,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE sleep_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          hours REAL NOT NULL,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE mood_entries (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          mood INTEGER NOT NULL,
          energy INTEGER NOT NULL,
          note TEXT,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE habit_completions (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          habit_key TEXT NOT NULL,
          date INTEGER NOT NULL
        );
        CREATE TABLE user_goals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          calorie_goal INTEGER NOT NULL,
          water_goal INTEGER NOT NULL,
          sleep_goal REAL NOT NULL,
          body_weight_kg REAL,
          protein_goal_g INTEGER,
          carbs_goal_g INTEGER,
          fat_goal_g INTEGER,
          sex TEXT,
          birth_year INTEGER,
          height_cm REAL,
          activity_level TEXT,
          goal_type TEXT,
          onboarding_done INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE body_metrics (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          weight_kg REAL NOT NULL,
          logged_at INTEGER NOT NULL
        );
        CREATE TABLE set_logs (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          workout_id TEXT NOT NULL,
          exercise_id TEXT NOT NULL,
          set_index INTEGER NOT NULL,
          reps INTEGER,
          weight_kg REAL,
          duration_sec INTEGER,
          distance_km REAL,
          is_personal_best INTEGER NOT NULL DEFAULT 0,
          completed_at INTEGER NOT NULL
        );
        PRAGMA user_version = 5;
      ''');

      final ts = baseTime.millisecondsSinceEpoch ~/ 1000;
      rawDb.execute('''
        INSERT INTO workouts (
          id, user_id, created_at, updated_at, is_deleted, sync_status,
          name, type, duration_min, performed_at
        ) VALUES (
          'w-old', 'u1', $ts, $ts, 0, 'synced',
          'Leg Day', 'strength', 50, $ts
        );
      ''');

      final db = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(db.close);

      final w = await db.workoutDao.getById('w-old');
      expect(w, isNotNull);
      expect(w!.isRoutine, isFalse);

      final planRepo = PlanRepository(db.weeklyPlanDao);
      final res = await planRepo.markRestDay(userId: 'u1', dayOfWeek: 7);
      expect(res.isSuccess, isTrue);
    });
  });

  group('Routines & Weekly Plan widget tests', () {
    testWidgets('assigning a routine to Monday updates WeeklyPlanScreen',
        (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final planRepo = PlanRepository(WeeklyPlanDao(db));
      final routineRepo = RoutineRepository(
        WorkoutDao(db),
        weeklyPlanDao: WeeklyPlanDao(db),
      );
      final now = DateTime(2026, 12, 4);
      await db.workoutDao.insertWorkout(
        WorkoutsCompanion.insert(
          id: 'r1',
          userId: 'u1',
          name: 'Full Body A',
          type: WorkoutType.strength,
          durationMin: 45,
          performedAt: now,
          isRoutine: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            planRepositoryProvider.overrideWithValue(planRepo),
            routineRepositoryProvider.overrideWithValue(routineRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WeeklyPlanScreen(),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('0 planned workouts this week'), findsOneWidget);
      await tester.tap(find.text('Monday'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Full Body A'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 planned workout this week'), findsOneWidget);
      expect(find.text('Full Body A'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('Dashboard shows planned routine and rest-day card',
        (tester) async {
      final now = DateTime(2026, 12, 4);
      final routine = Workout(
        id: 'r1',
        userId: 'u1',
        name: 'Upper Power',
        type: WorkoutType.strength,
        durationMin: 40,
        notes: null,
        performedAt: now,
        isRoutine: true,
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
        syncStatus: SyncStatus.synced,
      );

      final plannedState = DashboardViewModel.buildState(
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        moods: const [],
        workouts: const [],
        goals: null,
        breakdown: const WellnessBreakdown.empty(),
        streak: const StreakResult(currentStreak: 0, bestStreak: 0),
        displayName: 'Alex',
        now: now,
        todayPlan: TodayPlanResolution(
          kind: TodayPlanKind.plannedRoutine,
          routine: routine,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardStateProvider.overrideWith((_) => Stream.value(plannedState)),
            streakProvider.overrideWith(
              (_) => Stream.value(
                const StreakResult(currentStreak: 0, bestStreak: 0),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Upper Power'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Upper Power'), findsOneWidget);
      expect(find.text('Start workout'), findsOneWidget);
    });

    testWidgets('Dashboard shows rest-day card when today is rest day',
        (tester) async {
      final now = DateTime(2026, 12, 4);
      final restState = DashboardViewModel.buildState(
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        moods: const [],
        workouts: const [],
        goals: null,
        breakdown: const WellnessBreakdown.empty(),
        streak: const StreakResult(currentStreak: 0, bestStreak: 0),
        displayName: 'Alex',
        now: now,
        todayPlan: const TodayPlanResolution(kind: TodayPlanKind.restDay),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardStateProvider.overrideWith((_) => Stream.value(restState)),
            streakProvider.overrideWith(
              (_) => Stream.value(
                const StreakResult(currentStreak: 0, bestStreak: 0),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DashboardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Rest & recovery day'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Rest & recovery day'), findsOneWidget);
      expect(find.text('Start wind-down'), findsOneWidget);
    });

    testWidgets(
      'deleting a routine on WorkoutsScreen shows Undo and clears it from the plan safely',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final planDao = WeeklyPlanDao(db);
        final routineRepo = RoutineRepository(
          WorkoutDao(db),
          weeklyPlanDao: planDao,
        );
        final planRepo = PlanRepository(planDao);
        final now = DateTime(2026, 12, 4);

        await db.workoutDao.insertWorkout(
          WorkoutsCompanion.insert(
            id: 'r-del',
            userId: 'u1',
            name: 'Core Blast',
            type: WorkoutType.bodyweight,
            durationMin: 20,
            performedAt: now,
            isRoutine: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
        await planRepo.assignRoutine(
          userId: 'u1',
          dayOfWeek: 1,
          routineId: 'r-del',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWithValue('u1'),
              routineRepositoryProvider.overrideWithValue(routineRepo),
              planRepositoryProvider.overrideWithValue(planRepo),
              workoutListProvider.overrideWith(
                (_) => Stream.value(const <WorkoutListItem>[]),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WorkoutsScreen(),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Core Blast'), findsOneWidget);
        await tester.tap(find.byTooltip('Routine actions'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Delete'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Deleted routine "Core Blast"'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);

        final plans = await tester.runAsync(
          () => planRepo.watchPlan('u1').first,
        );
        expect(plans, isEmpty);

        // Unmount widget tree before closing in-memory Drift database.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  });
}
