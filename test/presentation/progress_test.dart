import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/repositories/badge_repository.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/repositories/habit_repository.dart';
import 'package:daily_vita/data/repositories/hydration_repository.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/data/repositories/mood_repository.dart';
import 'package:daily_vita/data/repositories/sleep_repository.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/exercise_type.dart';
import 'package:daily_vita/domain/insight_service.dart';
import 'package:daily_vita/domain/services/badge_service.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/progress/progress_screen.dart';
import 'package:daily_vita/presentation/progress/progress_view_model.dart';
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

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

class MockMoodRepository extends Mock implements MoodRepository {}

class MockGoalsRepository extends Mock implements GoalsRepository {}

class MockHabitRepository extends Mock implements HabitRepository {}

class MockBadgeRepository extends Mock implements BadgeRepository {}

class MockSyncService extends Mock implements SyncService {}

class MockUser extends Mock implements User {}

Workout _workout({
  required String id,
  required DateTime performedAt,
  int durationMin = 40,
}) {
  return Workout(
    id: id,
    userId: 'u1',
    name: 'Strength $id',
    type: WorkoutType.strength,
    durationMin: durationMin,
    performedAt: performedAt,
    isRoutine: false,
    createdAt: performedAt,
    updatedAt: performedAt,
    syncStatus: SyncStatus.pending,
    isDeleted: false,
  );
}

WorkoutExercise _exercise({
  required String id,
  required String workoutId,
  required String name,
  double weightKg = 0.0,
  required DateTime updatedAt,
}) {
  return WorkoutExercise(
    id: id,
    userId: 'u1',
    workoutId: workoutId,
    name: name,
    exerciseType: ExerciseType.strength,
    sets: 3,
    reps: 8,
    weightKg: weightKg,
    orderIndex: 0,
    createdAt: updatedAt,
    updatedAt: updatedAt,
    syncStatus: SyncStatus.pending,
    isDeleted: false,
  );
}

Meal _meal({
  required String id,
  required int calories,
  required DateTime loggedAt,
}) {
  return Meal(
    id: id,
    userId: 'u1',
    name: 'Meal $id',
    mealType: MealType.lunch,
    calories: calories,
    proteinG: 30,
    carbsG: 40,
    fatG: 15,
    loggedAt: loggedAt,
    createdAt: loggedAt,
    updatedAt: loggedAt,
    syncStatus: SyncStatus.pending,
    isDeleted: false,
  );
}

void main() {
  group('BadgeService unit tests', () {
    const service = BadgeService();

    test('all badges are locked with empty stats', () {
      final badges = service.evaluate(const BadgeStats.empty());
      expect(badges.length, 8);
      expect(badges.every((b) => !b.isUnlocked), isTrue);
      expect(badges.every((b) => b.current == 0), isTrue);
    });

    test('each badge unlocks at its exact threshold and reports progress', () {
      const belowThreshold = BadgeStats(
        workoutCount: 0,
        bestStreak: 6,
        waterGoalDays: 6,
        moodEntryCount: 4,
        mealLoggedDays: 6,
        maxScore: 79,
        maxDistanceKm: 4.9,
        timedTenMinCount: 4,
      );
      final locked = service.evaluate(belowThreshold);
      expect(locked.every((b) => !b.isUnlocked), isTrue);
      expect(
        locked.firstWhere((b) => b.id == BadgeIds.sevenDayStreak).progressLabel,
        '6 of 7 days',
      );

      const atThreshold = BadgeStats(
        workoutCount: 1,
        bestStreak: 7,
        waterGoalDays: 7,
        moodEntryCount: 5,
        mealLoggedDays: 7,
        maxScore: 80,
        maxDistanceKm: 5.0,
        timedTenMinCount: 5,
      );
      final unlocked = service.evaluate(atThreshold);
      expect(unlocked.every((b) => b.isUnlocked), isTrue);
    });

    test('detectNewUnlocks excludes previously unlocked badge IDs', () {
      const stats = BadgeStats(
        workoutCount: 2,
        bestStreak: 7,
        waterGoalDays: 3,
        moodEntryCount: 1,
        mealLoggedDays: 2,
        maxScore: 65,
      );
      final evaluated = service.evaluate(stats);

      final firstCheck = service.detectNewUnlocks(evaluated, const <String>{});
      expect(
        firstCheck.map((b) => b.id).toSet(),
        {BadgeIds.firstWorkout, BadgeIds.sevenDayStreak},
      );

      final secondCheck = service.detectNewUnlocks(
        evaluated,
        {BadgeIds.firstWorkout, BadgeIds.sevenDayStreak},
      );
      expect(secondCheck, isEmpty);
    });
  });

  group('ProgressViewModel unit tests', () {
    final now = DateTime(2026, 12, 10, 12, 0);

    test('builds 7-day and 30-day ranges with empty days and average score', () {
      final meals = [
        _meal(id: 'm1', calories: 2000, loggedAt: DateTime(2026, 12, 10, 12)),
        _meal(id: 'm2', calories: 2000, loggedAt: DateTime(2026, 12, 1, 12)),
      ];

      final week = ProgressViewModel.buildState(
        range: ProgressRange.week,
        metric: ProgressMetric.calories,
        meals: meals,
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        exercises: const [],
        moods: const [],
        goals: null,
        now: now,
      );

      expect(week.points.length, 7);
      expect(week.points.where((p) => p.hasData).length, 1);
      expect(week.averageScore, 25);

      final month = ProgressViewModel.buildState(
        range: ProgressRange.month,
        metric: ProgressMetric.calories,
        meals: meals,
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        exercises: const [],
        moods: const [],
        goals: null,
        now: now,
      );

      expect(month.points.length, 30);
      expect(month.points.where((p) => p.hasData).length, 2);
      expect(month.averageScore, 25);
    });

    test('computeHeaviestLift returns null when empty and finds max weightKg', () {
      expect(ProgressViewModel.computeHeaviestLift(const [], const []), isNull);

      final w1 = _workout(id: 'w1', performedAt: DateTime(2026, 12, 8));
      final w2 = _workout(id: 'w2', performedAt: DateTime(2026, 12, 10));
      final exercises = [
        _exercise(
          id: 'e1',
          workoutId: 'w1',
          name: 'Bench Press',
          weightKg: 75,
          updatedAt: DateTime(2026, 12, 8),
        ),
        _exercise(
          id: 'e2',
          workoutId: 'w2',
          name: 'Deadlift',
          weightKg: 120,
          updatedAt: DateTime(2026, 12, 10),
        ),
      ];

      final best = ProgressViewModel.computeHeaviestLift(exercises, [w1, w2]);
      expect(best, isNotNull);
      expect(best!.weightKg, 120);
      expect(best.exerciseName, 'Deadlift');
      expect(best.date, DateTime(2026, 12, 10));
    });
  });

  group('ProgressScreen widget tests', () {
    late MockMealRepository mockMeals;
    late MockHydrationRepository mockHydration;
    late MockSleepRepository mockSleep;
    late MockWorkoutRepository mockWorkouts;
    late MockMoodRepository mockMoods;
    late MockGoalsRepository mockGoals;
    late MockBadgeRepository mockBadges;
    late MockSyncService mockSync;
    late MockUser mockUser;

    setUp(() {
      mockMeals = MockMealRepository();
      mockHydration = MockHydrationRepository();
      mockSleep = MockSleepRepository();
      mockWorkouts = MockWorkoutRepository();
      mockMoods = MockMoodRepository();
      mockGoals = MockGoalsRepository();
      mockBadges = MockBadgeRepository();
      mockSync = MockSyncService();
      mockUser = MockUser();

      when(() => mockUser.uid).thenReturn('u1');
      when(() => mockUser.displayName).thenReturn('Alex');
      when(() => mockUser.email).thenReturn('alex@example.com');
      when(() => mockSync.syncNow()).thenAnswer((_) async {});
      when(() => mockBadges.getUnlockedBadges('u1'))
          .thenReturn(const <String, DateTime>{});
      when(
        () => mockBadges.markBadgesUnlocked(
          any(),
          any(),
          unlockedAt: any(named: 'unlockedAt'),
        ),
      ).thenAnswer((_) async {});
    });

    Widget buildTestApp({
      required List<Meal> meals,
      required List<Workout> workouts,
      required List<WorkoutExercise> exercises,
    }) {
      when(() => mockMeals.watchMeals('u1'))
          .thenAnswer((_) => Stream.value(meals));
      when(() => mockHydration.watchWaterLogs('u1'))
          .thenAnswer((_) => Stream.value(const <WaterLog>[]));
      when(() => mockSleep.watchSleepLogs('u1'))
          .thenAnswer((_) => Stream.value(const <SleepLog>[]));
      when(() => mockWorkouts.watchWorkouts('u1'))
          .thenAnswer((_) => Stream.value(workouts));
      when(() => mockWorkouts.watchExercisesForUser('u1'))
          .thenAnswer((_) => Stream.value(exercises));
      when(() => mockMoods.watchMoodEntries('u1'))
          .thenAnswer((_) => Stream.value(const <MoodEntry>[]));
      when(() => mockGoals.watchGoals('u1'))
          .thenAnswer((_) => Stream.value(null));

      return ProviderScope(
        overrides: [
          authStateProvider.overrideWith((_) => Stream.value(mockUser)),
          currentUserIdProvider.overrideWithValue('u1'),
          mealRepositoryProvider.overrideWithValue(mockMeals),
          hydrationRepositoryProvider.overrideWithValue(mockHydration),
          sleepRepositoryProvider.overrideWithValue(mockSleep),
          workoutRepositoryProvider.overrideWithValue(mockWorkouts),
          moodRepositoryProvider.overrideWithValue(mockMoods),
          goalsRepositoryProvider.overrideWithValue(mockGoals),
          badgeRepositoryProvider.overrideWithValue(mockBadges),
          syncServiceProvider.overrideWithValue(mockSync),
          profileBodyMetricsProvider
              .overrideWith((_) => Stream.value(const <BodyMetric>[])),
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
          home: const ProgressScreen(),
        ),
      );
    }

    testWidgets('empty state appears when user has no data', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          meals: const [],
          workouts: const [],
          exercises: const [],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No progress data yet'), findsOneWidget);
      expect(find.text('Go to Dashboard'), findsOneWidget);
    });

    testWidgets('Week/Month toggle updates the chart and locked badge opens progress sheet',
        (tester) async {
      final now = DateTime.now();
      when(() => mockBadges.getUnlockedBadges('u1')).thenReturn({
        BadgeIds.firstWorkout: now,
      });

      await tester.pumpWidget(
        buildTestApp(
          meals: [_meal(id: 'm1', calories: 1950, loggedAt: now)],
          workouts: [_workout(id: 'w1', performedAt: now)],
          exercises: [
            _exercise(
              id: 'e1',
              workoutId: 'w1',
              name: 'Squat',
              weightKg: 100,
              updatedAt: now,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp(r'Wellness score chart, average \d+ this week')),
        findsOneWidget,
      );

      await tester.tap(find.text('Month'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp(r'Wellness score chart, average \d+ this month')),
        findsOneWidget,
      );

      // Scroll to Badges card and tap locked "7-day streak" badge.
      await tester.scrollUntilVisible(
        find.text('7-day streak'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('7-day streak'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.lock_outline), findsWidgets);

      await tester.tap(find.text('7-day streak'));
      await tester.pumpAndSettle();

      expect(find.text('Reach a best wellness streak of 7 days.'), findsOneWidget);
    });

    testWidgets('unlock dialog appears once for a newly unlocked badge',
        (tester) async {
      final now = DateTime.now();
      // BadgeRepository returns empty map -> First workout is newly unlocked.
      when(() => mockBadges.getUnlockedBadges('u1'))
          .thenReturn(const <String, DateTime>{});

      await tester.pumpWidget(
        buildTestApp(
          meals: const [],
          workouts: [_workout(id: 'w1', performedAt: now)],
          exercises: const [],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Great job!'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);

      verify(
        () => mockBadges.markBadgesUnlocked(
          'u1',
          [BadgeIds.firstWorkout],
          unlockedAt: any(named: 'unlockedAt'),
        ),
      ).called(1);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      expect(find.text('Great job!'), findsNothing);
    });
  });
}
