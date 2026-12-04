import 'package:daily_vita/app/app.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/repositories/auth_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/insight_service.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_view_model.dart';
import 'package:daily_vita/presentation/habits/habits_view_model.dart';
import 'package:daily_vita/presentation/nutrition/nutrition_view_model.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/progress/progress_view_model.dart';
import 'package:daily_vita/presentation/workouts/weekly_plan_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_list_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:daily_vita/providers/wellness_providers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockSyncService extends Mock implements SyncService {}

class MockUser extends Mock implements User {}

void main() {
  late MockAuthRepository mockAuthRepo;
  late MockSyncService mockSyncService;
  late MockUser mockUser;

  setUp(() {
    mockAuthRepo = MockAuthRepository();
    mockSyncService = MockSyncService();
    mockUser = MockUser();

    when(() => mockUser.uid).thenReturn('u-nav-1');
    when(() => mockUser.displayName).thenReturn('Alex Morgan');
    when(() => mockUser.email).thenReturn('alex@dailyvita.app');

    when(() => mockSyncService.syncNow()).thenAnswer((_) async {});
    when(() => mockSyncService.dispose()).thenAnswer((_) async {});
    when(() => mockSyncService.state).thenReturn(const SyncState());
  });

  Widget buildApp({required User? user}) {
    when(() => mockAuthRepo.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
    when(() => mockAuthRepo.currentUser).thenReturn(user);

    return ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(mockAuthRepo),
        syncServiceProvider.overrideWithValue(mockSyncService),
        currentUserIdProvider.overrideWithValue(user?.uid),
        streakProvider.overrideWith(
          (_) =>
              Stream.value(const StreakResult(currentStreak: 0, bestStreak: 0)),
        ),
        workoutListProvider.overrideWith(
          (_) => Stream.value(const <WorkoutListItem>[]),
        ),
        nutritionDayProvider.overrideWith(
          (_) => Stream.value(
            NutritionViewModel.buildState(
              selectedDate: DateTime(2026, 12, 2),
              meals: const [],
              goals: null,
            ),
          ),
        ),
        habitsStateProvider.overrideWith(
          (_) => Stream.value(
            HabitsViewModel.buildState(
              waterLogs: const [],
              sleepLogs: const [],
              goals: null,
              workouts: const [],
              meals: const [],
              completions: const [],
              now: DateTime(2026, 12, 2),
            ),
          ),
        ),
        progressStateProvider.overrideWith(
          (_) => Stream.value(
            ProgressViewModel.buildState(
              range: ProgressRange.week,
              metric: ProgressMetric.calories,
              meals: const [],
              waterLogs: const [],
              sleepLogs: const [],
              workouts: const [],
              exercises: const [],
              moods: const [],
              goals: null,
              now: DateTime(2026, 12, 2),
            ),
          ),
        ),
        profileGoalsProvider.overrideWith(
          (_) => Stream.value(
            UserGoal(
              id: 'g-nav-1',
              userId: 'u-nav-1',
              calorieGoal: 2000,
              waterGoal: 8,
              sleepGoal: 8.0,
              onboardingDone: true,
              createdAt: DateTime(2026, 12, 2),
              updatedAt: DateTime(2026, 12, 2),
              isDeleted: false,
              syncStatus: SyncStatus.synced,
            ),
          ),
        ),
        profileBodyMetricsProvider.overrideWith(
          (_) => Stream.value(const <BodyMetric>[]),
        ),
        routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
        weeklyPlanStreamProvider.overrideWith((_) => Stream.value(const [])),
        todayPlannedMealsStreamProvider
            .overrideWith((_) => Stream.value(const [])),
        isOnlineProvider.overrideWithValue(true),
        weeklySummaryProvider.overrideWith(
          (_) => Stream.value(
            const InsightService().buildFromRaw(
              now: DateTime(2026, 12, 2, 10, 0),
              meals: const [],
              waterLogs: const [],
              sleepLogs: const [],
              workouts: const [],
              moods: const [],
              goals: null,
            ),
          ),
        ),
        dashboardStateProvider.overrideWith(
          (_) => Stream.value(
            DashboardViewModel.buildState(
              meals: const [],
              waterLogs: const [],
              sleepLogs: const [],
              moods: const [],
              workouts: const [],
              goals: null,
              breakdown: const WellnessBreakdown.empty(),
              streak: const StreakResult(currentStreak: 0, bestStreak: 0),
              displayName: user?.displayName,
              now: DateTime(2026, 12, 2, 10, 0),
            ),
          ),
        ),
      ],
      child: const DailyVitaApp(),
    );
  }

  testWidgets('signed-out user is redirected to /login', (tester) async {
    await tester.pumpWidget(buildApp(user: null));
    await tester.pumpAndSettle();

    expect(find.text('Log in'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('5 bottom navigation tabs render with expected labels', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp(user: mockUser));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Train'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Habits'), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);
  });

  testWidgets('tapping a tab shows its screen', (tester) async {
    await tester.pumpWidget(buildApp(user: mockUser));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    expect(find.text('Workouts'), findsOneWidget);

    await tester.tap(find.text('Food'));
    await tester.pumpAndSettle();
    expect(find.text('Nutrition'), findsOneWidget);
  });

  testWidgets('tapping the avatar opens /profile', (tester) async {
    await tester.pumpWidget(buildApp(user: mockUser));
    await tester.pumpAndSettle();

    expect(find.text('A'), findsOneWidget);
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();

    expect(find.text('Profile and Settings'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Android back on non-home tab returns to Home first', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp(user: mockUser));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Train'));
    await tester.pumpAndSettle();
    expect(find.text('Workouts'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Wellness Score'), findsOneWidget);
  });
}
