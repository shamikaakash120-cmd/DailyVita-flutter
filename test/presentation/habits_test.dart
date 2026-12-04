import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/widgets/vita_error_view.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/repositories/habit_repository.dart';
import 'package:daily_vita/data/repositories/hydration_repository.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/data/repositories/sleep_repository.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/presentation/habits/habits_screen.dart';
import 'package:daily_vita/presentation/habits/habits_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:daily_vita/providers/wellness_providers.dart';
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockHydrationRepository extends Mock implements HydrationRepository {}

class MockSleepRepository extends Mock implements SleepRepository {}

class MockGoalsRepository extends Mock implements GoalsRepository {}

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

class MockMealRepository extends Mock implements MealRepository {}

class MockHabitRepository extends Mock implements HabitRepository {}

class MockSyncService extends Mock implements SyncService {}

class MockUser extends Mock implements User {}

HabitCompletion _completion({
  required String id,
  required String habitKey,
  required DateTime date,
}) {
  return HabitCompletion(
    id: id,
    userId: 'u1',
    habitKey: habitKey,
    date: DateTime(date.year, date.month, date.day),
    createdAt: date,
    updatedAt: date,
    syncStatus: SyncStatus.pending,
    isDeleted: false,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(DateTime(2026, 12, 2));
  });

  group('HabitRepository.calculateHabitStreak', () {
    final now = DateTime(2026, 12, 5, 10, 0);

    test('returns 0 when completions list is empty', () {
      expect(
        HabitRepository.calculateHabitStreak(const [], HabitKeys.water, now: now),
        0,
      );
    });

    test('counts consecutive days ending today', () {
      final completions = [
        _completion(id: '1', habitKey: HabitKeys.water, date: DateTime(2026, 12, 5)),
        _completion(id: '2', habitKey: HabitKeys.water, date: DateTime(2026, 12, 4)),
        _completion(id: '3', habitKey: HabitKeys.water, date: DateTime(2026, 12, 3)),
      ];
      expect(
        HabitRepository.calculateHabitStreak(completions, HabitKeys.water, now: now),
        3,
      );
    });

    test('counts consecutive days ending yesterday when today is not yet completed', () {
      final completions = [
        _completion(id: '1', habitKey: HabitKeys.workout, date: DateTime(2026, 12, 4)),
        _completion(id: '2', habitKey: HabitKeys.workout, date: DateTime(2026, 12, 3)),
      ];
      expect(
        HabitRepository.calculateHabitStreak(completions, HabitKeys.workout, now: now),
        2,
      );
    });

    test('returns 0 when streak is broken before yesterday', () {
      final completions = [
        _completion(id: '1', habitKey: HabitKeys.meals, date: DateTime(2026, 12, 2)),
        _completion(id: '2', habitKey: HabitKeys.meals, date: DateTime(2026, 12, 1)),
      ];
      expect(
        HabitRepository.calculateHabitStreak(completions, HabitKeys.meals, now: now),
        0,
      );
    });
  });

  group('HydrationRepository & SleepRepository offline-first rules', () {
    late AppDatabase db;
    late HydrationRepository hydrationRepo;
    late SleepRepository sleepRepo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      hydrationRepo = HydrationRepository(db.waterLogsDao);
      sleepRepo = SleepRepository(db.sleepLogsDao);
    });

    tearDown(() async {
      await db.close();
    });

    test('removeLatestGlassForDay never goes below 0', () async {
      final day = DateTime(2026, 12, 2);
      final emptyResult = await hydrationRepo.removeLatestGlassForDay('u1', day);
      expect(emptyResult, isA<Success<String?>>());
      expect((emptyResult as Success<String?>).data, isNull);

      final logsBefore = await hydrationRepo.watchWaterLogsForDay('u1', day).first;
      expect(logsBefore, isEmpty);

      await hydrationRepo.logWater(
        userId: 'u1',
        glasses: 1,
        loggedAt: DateTime(2026, 12, 2, 9),
      );
      await hydrationRepo.logWater(
        userId: 'u1',
        glasses: 1,
        loggedAt: DateTime(2026, 12, 2, 10),
      );

      final removeResult = await hydrationRepo.removeLatestGlassForDay('u1', day);
      expect(removeResult, isA<Success<String?>>());
      expect((removeResult as Success<String?>).data, isNotNull);

      final logsAfter = await hydrationRepo.watchWaterLogsForDay('u1', day).first;
      expect(logsAfter.length, 1);
    });

    test('saveSleepForDay replaces existing entry for the same day', () async {
      final day = DateTime(2026, 12, 2);
      final first = await sleepRepo.saveSleepForDay(
        userId: 'u1',
        hours: 6.5,
        date: day,
      );
      expect(first, isA<Success<String>>());

      final second = await sleepRepo.saveSleepForDay(
        userId: 'u1',
        hours: 8.0,
        date: day,
      );
      expect(second, isA<Success<String>>());

      final logs = await sleepRepo.watchSleepLogsForDay('u1', day).first;
      expect(logs.length, 1);
      expect(logs.first.hours, 8.0);
    });
  });

  group('HabitsViewModel.buildState rules', () {
    test('marks water, workout, and meals completed when daily targets are met', () {
      final now = DateTime(2026, 12, 2, 14, 0);
      final state = HabitsViewModel.buildState(
        waterLogs: List.generate(
          8,
          (i) => WaterLog(
            id: 'w$i',
            userId: 'u1',
            glasses: 1,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            syncStatus: SyncStatus.pending,
            isDeleted: false,
          ),
        ),
        sleepLogs: [
          SleepLog(
            id: 's1',
            userId: 'u1',
            hours: 7.5,
            loggedAt: DateTime(2026, 12, 2),
            createdAt: now,
            updatedAt: now,
            syncStatus: SyncStatus.pending,
            isDeleted: false,
          ),
        ],
        goals: UserGoal(
          id: 'u1',
          userId: 'u1',
          calorieGoal: 2000,
          waterGoal: 8,
          sleepGoal: 8,
          onboardingDone: true,
          createdAt: now,
          updatedAt: now,
          syncStatus: SyncStatus.pending,
          isDeleted: false,
        ),
        workouts: [
          Workout(
            id: 'wo1',
            userId: 'u1',
            name: 'Run',
            type: WorkoutType.cardio,
            durationMin: 30,
            performedAt: now,
            isRoutine: false,
            createdAt: now,
            updatedAt: now,
            syncStatus: SyncStatus.pending,
            isDeleted: false,
          ),
        ],
        meals: List.generate(
          3,
          (i) => Meal(
            id: 'm$i',
            userId: 'u1',
            name: 'Meal $i',
            mealType: MealType.lunch,
            calories: 500,
            proteinG: 30,
            carbsG: 40,
            fatG: 15,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            syncStatus: SyncStatus.pending,
            isDeleted: false,
          ),
        ),
        completions: const [],
        now: now,
      );

      expect(state.waterGlasses, 8);
      expect(state.isWaterGoalReached, isTrue);
      expect(state.sleepLog?.hours, 7.5);
      expect(state.habits.every((h) => h.doneToday), isTrue);
    });
  });

  group('HabitsScreen widget tests', () {
    late MockHydrationRepository mockHydration;
    late MockSleepRepository mockSleep;
    late MockGoalsRepository mockGoals;
    late MockWorkoutRepository mockWorkouts;
    late MockMealRepository mockMeals;
    late MockHabitRepository mockHabits;
    late MockSyncService mockSync;
    late MockUser mockUser;

    setUp(() {
      mockHydration = MockHydrationRepository();
      mockSleep = MockSleepRepository();
      mockGoals = MockGoalsRepository();
      mockWorkouts = MockWorkoutRepository();
      mockMeals = MockMealRepository();
      mockHabits = MockHabitRepository();
      mockSync = MockSyncService();
      mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('u1');
      when(() => mockUser.displayName).thenReturn('Alex');
      when(() => mockUser.email).thenReturn('alex@example.com');
      when(() => mockSync.syncNow()).thenAnswer((_) async {});
      when(
        () => mockHydration.logWater(
          userId: any(named: 'userId'),
          glasses: any(named: 'glasses'),
          loggedAt: any(named: 'loggedAt'),
        ),
      ).thenAnswer((_) async => const Success('log-1'));
      when(
        () => mockHydration.removeLatestGlassForDay(any(), any()),
      ).thenAnswer((_) async => const Success('log-1'));
      when(
        () => mockSleep.saveSleepForDay(
          userId: any(named: 'userId'),
          hours: any(named: 'hours'),
          date: any(named: 'date'),
        ),
      ).thenAnswer((_) async => const Success('sleep-1'));
    });

    Widget buildTestApp({
      required Stream<HabitsState> habitsStream,
    }) {
      return ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => Stream.value(mockUser)),
          currentUserIdProvider.overrideWithValue('u1'),
          hydrationRepositoryProvider.overrideWithValue(mockHydration),
          sleepRepositoryProvider.overrideWithValue(mockSleep),
          goalsRepositoryProvider.overrideWithValue(mockGoals),
          workoutRepositoryProvider.overrideWithValue(mockWorkouts),
          mealRepositoryProvider.overrideWithValue(mockMeals),
          habitRepositoryProvider.overrideWithValue(mockHabits),
          syncServiceProvider.overrideWithValue(mockSync),
          streakProvider.overrideWith(
            (_) => Stream.value(const StreakResult(currentStreak: 4, bestStreak: 7)),
          ),
          habitsStateProvider.overrideWith((_) => habitsStream),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const HabitsScreen(),
        ),
      );
    }

    testWidgets('"+ 1 glass" calls logWater and "-" is disabled when glasses == 0',
        (tester) async {
      final state = HabitsViewModel.buildState(
        waterLogs: const [],
        sleepLogs: const [],
        goals: null,
        workouts: const [],
        meals: const [],
        completions: const [],
        now: DateTime(2026, 12, 2),
      );

      await tester.pumpWidget(buildTestApp(habitsStream: Stream.value(state)));
      await tester.pumpAndSettle();

      final decrementButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, '-'),
      );
      expect(decrementButton.onPressed, isNull);

      await tester.tap(find.text('+ 1 glass'));
      await tester.pumpAndSettle();

      verify(
        () => mockHydration.logWater(
          userId: 'u1',
          glasses: 1,
          loggedAt: any(named: 'loggedAt'),
        ),
      ).called(1);
    });

    testWidgets('"-" calls removeLatestGlassForDay when glasses > 0',
        (tester) async {
      final now = DateTime(2026, 12, 2);
      final state = HabitsViewModel.buildState(
        waterLogs: [
          WaterLog(
            id: 'w1',
            userId: 'u1',
            glasses: 2,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            syncStatus: SyncStatus.pending,
            isDeleted: false,
          ),
        ],
        sleepLogs: const [],
        goals: null,
        workouts: const [],
        meals: const [],
        completions: const [],
        now: now,
      );

      await tester.pumpWidget(buildTestApp(habitsStream: Stream.value(state)));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, '-'));
      await tester.pumpAndSettle();

      verify(() => mockHydration.removeLatestGlassForDay('u1', any())).called(1);
    });

    testWidgets('sleep bottom sheet opens and saves via SleepRepository',
        (tester) async {
      final state = HabitsViewModel.buildState(
        waterLogs: const [],
        sleepLogs: const [],
        goals: null,
        workouts: const [],
        meals: const [],
        completions: const [],
        now: DateTime(2026, 12, 2),
      );

      await tester.pumpWidget(buildTestApp(habitsStream: Stream.value(state)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log sleep'));
      await tester.pumpAndSettle();

      expect(find.text('Save'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verify(
        () => mockSleep.saveSleepForDay(
          userId: 'u1',
          hours: any(named: 'hours'),
          date: any(named: 'date'),
        ),
      ).called(1);
    });

    testWidgets('habit rows show checked and unchecked state', (tester) async {
      final now = DateTime(2026, 12, 2);
      final state = HabitsViewModel.buildState(
        waterLogs: [
          WaterLog(
            id: 'w1',
            userId: 'u1',
            glasses: 8,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            syncStatus: SyncStatus.pending,
            isDeleted: false,
          ),
        ],
        sleepLogs: const [],
        goals: null,
        workouts: const [],
        meals: const [],
        completions: const [],
        now: now,
      );

      await tester.pumpWidget(buildTestApp(habitsStream: Stream.value(state)));
      await tester.pumpAndSettle();

      expect(find.text('Drink 8 glasses'), findsOneWidget);
      expect(find.text('Workout'), findsOneWidget);
      expect(find.text('Log all meals'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('shows VitaErrorView on stream failure', (tester) async {
      await tester.pumpWidget(
        buildTestApp(habitsStream: Stream.error(Exception('boom'))),
      );
      await tester.pumpAndSettle();

      expect(find.byType(VitaErrorView), findsOneWidget);
      expect(find.textContaining('boom'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });
}
