import 'dart:async';

import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/repositories/habit_repository.dart';
import 'package:daily_vita/data/repositories/hydration_repository.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/data/repositories/mood_repository.dart';
import 'package:daily_vita/data/repositories/sleep_repository.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/insight_service.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_screen.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_view_model.dart';
import 'package:daily_vita/presentation/workouts/weekly_plan_screen.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:daily_vita/providers/wellness_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockMealRepository extends Mock implements MealRepository {}

class MockHydrationRepository extends Mock implements HydrationRepository {}

class MockSleepRepository extends Mock implements SleepRepository {}

class MockMoodRepository extends Mock implements MoodRepository {}

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

class MockHabitRepository extends Mock implements HabitRepository {}

class MockGoalsRepository extends Mock implements GoalsRepository {}

class MockSyncService extends Mock implements SyncService {}

class MockUser extends Mock implements User {}

void main() {
  group('DashboardViewModel.buildState unit tests', () {
    test('maps empty data cleanly with default goals', () {
      final state = DashboardViewModel.buildState(
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        moods: const [],
        workouts: const [],
        goals: null,
        breakdown: const WellnessBreakdown.empty(),
        streak: const StreakResult(currentStreak: 0, bestStreak: 0),
        displayName: null,
        now: DateTime(2026, 12, 2, 9, 0),
      );

      expect(state.greeting, 'Good morning');
      expect(state.hasAnyData, isFalse);
      expect(state.caloriesConsumed, 0);
      expect(state.calorieGoal, 2000);
      expect(state.waterGlasses, 0);
      expect(state.waterGoal, 8);
      expect(state.sleepHours, isNull);
      expect(state.moodScore, isNull);
      expect(state.latestWorkout, isNull);
      expect(DashboardViewModel.formatSleepDuration(state.sleepHours), 'Not logged');
      expect(DashboardViewModel.formatMoodLabel(state.moodScore), 'Not logged');
    });

    test('maps normal data and formats sleep, mood, and greeting', () {
      final now = DateTime(2026, 12, 2, 14, 0);
      final state = DashboardViewModel.buildState(
        meals: [
          Meal(
            id: 'm1',
            userId: 'u1',
            name: 'Lunch',
            mealType: MealType.lunch,
            calories: 650,
            proteinG: 35,
            carbsG: 60,
            fatG: 20,
            notes: null,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.pending,
          ),
        ],
        waterLogs: [
          WaterLog(
            id: 'w1',
            userId: 'u1',
            glasses: 5,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.pending,
          ),
        ],
        sleepLogs: [
          SleepLog(
            id: 's1',
            userId: 'u1',
            hours: 7.17,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.pending,
          ),
        ],
        moods: [
          MoodEntry(
            id: 'mo1',
            userId: 'u1',
            mood: 4,
            energy: 4,
            note: null,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.pending,
          ),
        ],
        workouts: [
          Workout(
            id: 'wk1',
            userId: 'u1',
            name: 'Upper Body Push',
            type: WorkoutType.strength,
            durationMin: 45,
            notes: null,
            performedAt: now,
            isRoutine: false,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.pending,
          ),
        ],
        goals: UserGoal(
          id: 'g1',
          userId: 'u1',
          calorieGoal: 2200,
          waterGoal: 10,
          sleepGoal: 8.0,
          onboardingDone: true,
          createdAt: now,
          updatedAt: now,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
        breakdown: const WellnessBreakdown(
          total: 78,
          caloriesScore: 70,
          waterScore: 50,
          workoutScore: 100,
          sleepScore: 90,
          moodScore: 100,
        ),
        streak: const StreakResult(currentStreak: 4, bestStreak: 9),
        displayName: 'Alex Morgan',
        now: now,
      );

      expect(state.greeting, 'Good afternoon, Alex');
      expect(state.hasAnyData, isTrue);
      expect(state.caloriesConsumed, 650);
      expect(state.calorieGoal, 2200);
      expect(state.waterGlasses, 5);
      expect(state.currentStreak, 4);
      expect(state.todayWorkout?.name, 'Upper Body Push');
      expect(DashboardViewModel.formatSleepDuration(state.sleepHours), '7h 10m');
      expect(DashboardViewModel.formatMoodLabel(state.moodScore), 'Good');
    });

    test('handles goals of 0 without crashing', () {
      final now = DateTime(2026, 12, 2, 20, 0);
      final state = DashboardViewModel.buildState(
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        moods: const [],
        workouts: const [],
        goals: UserGoal(
          id: 'g0',
          userId: 'u1',
          calorieGoal: 0,
          waterGoal: 0,
          sleepGoal: 0,
          onboardingDone: true,
          createdAt: now,
          updatedAt: now,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
        breakdown: const WellnessBreakdown.empty(),
        streak: const StreakResult(currentStreak: 0, bestStreak: 0),
        displayName: 'Alex',
        now: now,
      );

      expect(state.greeting, 'Good evening, Alex');
      expect(state.calorieGoal, 0);
      expect(state.waterGoal, 0);
      expect(state.sleepGoal, 0);
    });
  });

  group('DashboardScreen widget tests', () {
    late MockMealRepository mealRepo;
    late MockHydrationRepository hydrationRepo;
    late MockSleepRepository sleepRepo;
    late MockMoodRepository moodRepo;
    late MockWorkoutRepository workoutRepo;
    late MockHabitRepository habitRepo;
    late MockGoalsRepository goalsRepo;
    late MockSyncService syncService;
    late MockUser mockUser;

    setUpAll(() {
      registerFallbackValue(DateTime(2026));
    });

    setUp(() {
      mealRepo = MockMealRepository();
      hydrationRepo = MockHydrationRepository();
      sleepRepo = MockSleepRepository();
      moodRepo = MockMoodRepository();
      workoutRepo = MockWorkoutRepository();
      habitRepo = MockHabitRepository();
      goalsRepo = MockGoalsRepository();
      syncService = MockSyncService();
      mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('u1');
      when(() => mockUser.displayName).thenReturn('Alex Morgan');
      when(() => mockUser.email).thenReturn('alex@dailyvita.app');

      when(() => syncService.syncNow()).thenAnswer((_) async {});
      when(() => syncService.dispose()).thenAnswer((_) async {});
      when(() => syncService.state).thenReturn(const SyncState());

      when(() => mealRepo.watchMealsForDay(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      when(() => hydrationRepo.watchWaterLogsForDay(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      when(() => sleepRepo.watchSleepLogsForDay(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      when(() => moodRepo.watchMoodEntriesForDay(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      when(() => workoutRepo.watchWorkouts(any()))
          .thenAnswer((_) => Stream.value(const []));
      when(() => habitRepo.watchHabitCompletionsForDay(any(), any()))
          .thenAnswer((_) => Stream.value(const []));
      when(() => goalsRepo.watchGoals(any()))
          .thenAnswer((_) => Stream.value(null));
    });

    Widget buildDashboard() {
      return ProviderScope(
        overrides: [
          authStateProvider.overrideWithValue(AsyncData(mockUser)),
          currentUserIdProvider.overrideWithValue('u1'),
          mealRepositoryProvider.overrideWithValue(mealRepo),
          hydrationRepositoryProvider.overrideWithValue(hydrationRepo),
          sleepRepositoryProvider.overrideWithValue(sleepRepo),
          moodRepositoryProvider.overrideWithValue(moodRepo),
          workoutRepositoryProvider.overrideWithValue(workoutRepo),
          habitRepositoryProvider.overrideWithValue(habitRepo),
          goalsRepositoryProvider.overrideWithValue(goalsRepo),
          syncServiceProvider.overrideWithValue(syncService),
          streakProvider.overrideWith(
            (_) => Stream.value(const StreakResult(currentStreak: 0, bestStreak: 0)),
          ),
          weeklyPlanStreamProvider.overrideWith((_) => Stream.value(const [])),
          routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          todayPlannedMealsStreamProvider
              .overrideWith((_) => Stream.value(const [])),
          weeklySummaryProvider.overrideWith(
            (_) => Stream.value(
              const InsightService().buildFromRaw(
                now: DateTime(2026, 12, 4),
                meals: const [],
                waterLogs: const [],
                sleepLogs: const [],
                workouts: const [],
                moods: const [],
                goals: null,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DashboardScreen(),
        ),
      );
    }

    testWidgets('greeting shows first name and empty state appears with no data',
        (tester) async {
      await tester.pumpWidget(buildDashboard());
      await tester.pumpAndSettle();

      expect(find.textContaining('Alex'), findsOneWidget);
      expect(
        find.text('Log your first meal or workout to see your score'),
        findsOneWidget,
      );
    });

    testWidgets('water "+ 1" button calls HydrationRepository.logWater once',
        (tester) async {
      when(
        () => hydrationRepo.logWater(
          userId: any(named: 'userId'),
          glasses: any(named: 'glasses'),
          loggedAt: any(named: 'loggedAt'),
        ),
      ).thenAnswer((_) async => const Success('water-1'));

      await tester.pumpWidget(buildDashboard());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('+ 1'), 200);
      await tester.tap(find.text('+ 1'));
      await tester.pumpAndSettle();

      verify(
        () => hydrationRepo.logWater(
          userId: 'u1',
          glasses: 1,
          loggedAt: any(named: 'loggedAt'),
        ),
      ).called(1);
    });

    testWidgets('error view appears on stream failure and Retry reloads',
        (tester) async {
      var shouldFail = true;
      when(() => mealRepo.watchMealsForDay(any(), any())).thenAnswer((_) {
        if (shouldFail) {
          return Stream<List<Meal>>.error('Database read failed');
        }
        return Stream.value(const []);
      });

      await tester.pumpWidget(buildDashboard());
      await tester.pumpAndSettle();

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Wellness Score'), findsOneWidget);
    });
  });
}
