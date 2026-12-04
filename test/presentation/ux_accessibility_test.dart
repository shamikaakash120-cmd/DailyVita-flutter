import 'package:daily_vita/core/services/notification_service.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/widgets/daily_vita_app_bar.dart';
import 'package:daily_vita/core/widgets/vita_ring.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/repositories/auth_repository.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/insight_service.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_screen.dart';
import 'package:daily_vita/presentation/dashboard/dashboard_view_model.dart';
import 'package:daily_vita/presentation/dashboard/widgets/staggered_reveal.dart';
import 'package:daily_vita/presentation/habits/habits_screen.dart';
import 'package:daily_vita/presentation/habits/habits_view_model.dart';
import 'package:daily_vita/presentation/mood/mood_screen.dart';
import 'package:daily_vita/presentation/mood/mood_view_model.dart';
import 'package:daily_vita/presentation/profile/profile_screen.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

class MockUser extends Mock implements User {}

class MockSyncService extends Mock implements SyncService {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockGoalsRepository extends Mock implements GoalsRepository {}

class MockNotificationService extends Mock implements NotificationService {}

void main() {
  late MockUser mockUser;
  late MockSyncService mockSync;
  late MockAuthRepository mockAuth;
  late MockGoalsRepository mockGoals;
  late MockNotificationService mockNotifications;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    mockUser = MockUser();
    mockSync = MockSyncService();
    mockAuth = MockAuthRepository();
    mockGoals = MockGoalsRepository();
    mockNotifications = MockNotificationService();

    when(() => mockUser.uid).thenReturn('u1');
    when(() => mockUser.displayName).thenReturn('Alex Morgan');
    when(() => mockUser.email).thenReturn('alex@example.com');
    when(() => mockSync.syncNow()).thenAnswer((_) async {});
    when(() => mockGoals.watchGoals('u1'))
        .thenAnswer((_) => Stream<UserGoal?>.value(null));
  });

  Widget wrapSmallScaled(Widget child) {
    final now = DateTime(2026, 12, 3, 10, 0);
    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((_) => Stream.value(mockUser)),
        currentUserIdProvider.overrideWithValue('u1'),
        authRepositoryProvider.overrideWithValue(mockAuth),
        goalsRepositoryProvider.overrideWithValue(mockGoals),
        syncServiceProvider.overrideWithValue(mockSync),
        notificationServiceProvider.overrideWithValue(mockNotifications),
        profileBodyMetricsProvider
            .overrideWith((_) => Stream.value(const <BodyMetric>[])),
        streakProvider.overrideWith(
          (_) => Stream.value(const StreakResult(currentStreak: 3, bestStreak: 5)),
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
              streak: const StreakResult(currentStreak: 3, bestStreak: 5),
              displayName: 'Alex Morgan',
              now: now,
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
              now: now,
            ),
          ),
        ),
        moodEntriesStreamProvider.overrideWith(
          (_) => Stream.value(const <MoodEntry>[]),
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
              now: now,
            ),
          ),
        ),
        profileGoalsProvider.overrideWith((_) => Stream<UserGoal?>.value(null)),
        todayPlannedMealsStreamProvider
            .overrideWith((_) => Stream.value(const [])),
        weeklySummaryProvider.overrideWith(
          (_) => Stream.value(
            const InsightService().buildFromRaw(
              now: now,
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
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: child,
        ),
      ),
    );
  }

  group('Text scaling 2.0 on 360x640 screens without overflow', () {
    for (final entry in <String, Widget>{
      'DashboardScreen': const DashboardScreen(),
      'HabitsScreen': const HabitsScreen(),
      'MoodScreen': const MoodScreen(),
      'ProgressScreen': const ProgressScreen(),
      'ProfileScreen': const ProfileScreen(),
    }.entries) {
      testWidgets('${entry.key} renders at 360x640 with 2.0 text scale',
          (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(wrapSmallScaled(entry.value));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Semantics & reduced motion', () {
    testWidgets('DailyVitaAppBar avatar icon button exposes semantic label',
        (tester) async {
      await tester.pumpWidget(
        wrapSmallScaled(
          const Scaffold(appBar: DailyVitaAppBar(title: 'Dashboard')),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp('Open profile and settings')),
        findsOneWidget,
      );
    });

    testWidgets('VitaRing and StaggeredReveal skip animation when disableAnimations is true',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: Column(
                children: [
                  VitaRing(value: 84, label: 'Excellent'),
                  StaggeredReveal(
                    index: 3,
                    child: Text('Instant card'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      // Single pump (no settle): final state must already be rendered.
      await tester.pump();

      expect(find.text('84'), findsOneWidget);
      final fade = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(StaggeredReveal),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, 1.0);
    });
  });
}
