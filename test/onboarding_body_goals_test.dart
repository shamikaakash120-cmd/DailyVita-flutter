import 'package:daily_vita/app/app.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/utils/units_formatter.dart';
import 'package:daily_vita/core/validators/form_validators.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/daos/body_metrics_dao.dart';
import 'package:daily_vita/data/local/daos/user_goals_dao.dart';
import 'package:daily_vita/data/models/body_metric_model.dart';
import 'package:daily_vita/data/models/user_goal_model.dart';
import 'package:daily_vita/data/repositories/body_metrics_repository.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/goal_calculator.dart';
import 'package:daily_vita/presentation/onboarding/onboarding_screen.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/progress/progress_screen.dart';
import 'package:daily_vita/presentation/progress/progress_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

class _MockUser extends Mock implements User {}

class _MockSyncService extends Mock implements SyncService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('GoalCalculator unit tests', () {
    test('computes Mifflin-St Jeor BMR for male, female, and other', () {
      // Male: 10*70 + 6.25*175 - 5*28 + 5 = 700 + 1093.75 - 140 + 5 = 1658.75
      final male = GoalCalculator.computeBmr(
        sex: UserSex.male,
        weightKg: 70,
        heightCm: 175,
        age: 28,
      );
      expect(male, closeTo(1658.75, 0.01));

      // Female: 10*60 + 6.25*165 - 5*25 - 161 = 600 + 1031.25 - 125 - 161 = 1345.25
      final female = GoalCalculator.computeBmr(
        sex: UserSex.female,
        weightKg: 60,
        heightCm: 165,
        age: 25,
      );
      expect(female, closeTo(1345.25, 0.01));

      // Other: average of male and female for same inputs
      final m = GoalCalculator.computeBmr(
        sex: UserSex.male,
        weightKg: 65,
        heightCm: 170,
        age: 30,
      );
      final f = GoalCalculator.computeBmr(
        sex: UserSex.female,
        weightKg: 65,
        heightCm: 170,
        age: 30,
      );
      final o = GoalCalculator.computeBmr(
        sex: UserSex.other,
        weightKg: 65,
        heightCm: 170,
        age: 30,
      );
      expect(o, closeTo((m + f) / 2, 0.01));
    });

    test('computes TDEE, calorie goal, clamping, and rounding to nearest 10', () {
      final tdee = GoalCalculator.computeTdee(1658.75, ActivityLevel.moderate);
      expect(tdee, closeTo(2571.06, 0.05));

      expect(GoalCalculator.computeCalorieGoal(tdee, GoalType.maintain), 2570);
      expect(GoalCalculator.computeCalorieGoal(tdee, GoalType.lose), 2070);
      expect(GoalCalculator.computeCalorieGoal(tdee, GoalType.gain), 2870);

      // Clamping bounds
      expect(GoalCalculator.computeCalorieGoal(800, GoalType.lose), 1200);
      expect(GoalCalculator.computeCalorieGoal(5000, GoalType.gain), 4500);
    });

    test('computes macros summing close to calorie goal and never negative', () {
      final maintainMacros = GoalCalculator.computeMacros(
        calorieGoal: 2400,
        weightKg: 75,
        goalType: GoalType.maintain,
      );
      expect(maintainMacros.proteinG, 120); // 75 * 1.6
      expect(maintainMacros.fatG, 67); // 2400 * 0.25 / 9 = 66.67 -> 67
      final totalKcal = (maintainMacros.proteinG * 4) +
          (maintainMacros.carbsG * 4) +
          (maintainMacros.fatG * 9);
      expect((totalKcal - 2400).abs(), lessThanOrEqualTo(15));

      final loseMacros = GoalCalculator.computeMacros(
        calorieGoal: 1200,
        weightKg: 90,
        goalType: GoalType.lose,
      );
      expect(loseMacros.proteinG, 162); // 90 * 1.8
      expect(loseMacros.carbsG, greaterThanOrEqualTo(0));
    });

    test('computes water goal clamped 6-14 and BMI categories', () {
      expect(GoalCalculator.computeWaterGoal(40), 6); // 40*35/250 = 5.6 -> 6
      expect(GoalCalculator.computeWaterGoal(70), 10); // 70*35/250 = 9.8 -> 10
      expect(GoalCalculator.computeWaterGoal(120), 14); // 120*35/250 = 16.8 -> 14

      expect(
        GoalCalculator.computeBmi(weightKg: 50, heightCm: 175).category,
        'Underweight',
      );
      expect(
        GoalCalculator.computeBmi(weightKg: 70, heightCm: 175).category,
        'Normal',
      );
      expect(
        GoalCalculator.computeBmi(weightKg: 82, heightCm: 175).category,
        'Overweight',
      );
      expect(
        GoalCalculator.computeBmi(weightKg: 100, heightCm: 175).category,
        'Obese',
      );
      expect(
        GoalCalculator.computeBmi(weightKg: 70, heightCm: 0).category,
        'Unknown',
      );
    });
  });

  group('Body & Onboarding validators', () {
    test('birthYear enforces age 13-100', () {
      expect(FormValidators.birthYear('', currentYear: 2026), isNotNull);
      expect(FormValidators.birthYear('2020', currentYear: 2026), isNotNull);
      expect(FormValidators.birthYear('1910', currentYear: 2026), isNotNull);
      expect(FormValidators.birthYear('1998', currentYear: 2026), isNull);
    });

    test('heightCm enforces 100-250', () {
      expect(FormValidators.heightCm('99'), isNotNull);
      expect(FormValidators.heightCm('251'), isNotNull);
      expect(FormValidators.heightCm('172'), isNull);
    });

    test('requiredBodyWeight enforces 30-300 kg in selected unit', () {
      expect(FormValidators.requiredBodyWeight('29', WeightUnit.kg), isNotNull);
      expect(
        FormValidators.requiredBodyWeight('301', WeightUnit.kg),
        isNotNull,
      );
      expect(FormValidators.requiredBodyWeight('72.5', WeightUnit.kg), isNull);
      expect(FormValidators.requiredBodyWeight('160', WeightUnit.lb), isNull);
    });
  });

  group('BodyMetrics one-entry-per-day & v3->v4 migration', () {
    test('logging weight twice on same day replaces existing entry', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = BodyMetricsRepository(BodyMetricsDao(db));

      final day = DateTime(2026, 12, 3, 8, 0);
      await repo.logWeight(userId: 'u1', weightKg: 75.0, loggedAt: day);
      await repo.logWeight(
        userId: 'u1',
        weightKg: 74.5,
        loggedAt: DateTime(2026, 12, 3, 20, 0),
      );

      final all = await db.bodyMetricsDao.watchAll('u1').first;
      expect(all.length, 1);
      expect(all.first.weightKg, 74.5);
    });

    test('UserGoalModel and BodyMetricModel handle legacy & new maps', () {
      final now = DateTime(2026, 12, 3, 10, 0);
      final legacyGoal = UserGoalModel.fromMap({
        'id': 'g1',
        'userId': 'u1',
        'calorieGoal': 2000,
        'waterGoal': 8,
        'sleepGoal': 8.0,
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
      });
      expect(legacyGoal.onboardingDone, isFalse);
      expect(legacyGoal.proteinGoalG, isNull);

      final metric = BodyMetricModel(
        id: 'bm1',
        userId: 'u1',
        weightKg: 72.4,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final decodedMetric = BodyMetricModel.fromMap(metric.toMap());
      expect(decodedMetric.weightKg, 72.4);
    });

    test('migrates v3 database to v4 preserving user_goals and creating body_metrics',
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
          body_weight_kg REAL
        );
        PRAGMA user_version = 3;
      ''');

      final ts = DateTime(2026, 12, 1, 8, 0).millisecondsSinceEpoch ~/ 1000;
      rawDb.execute('''
        INSERT INTO user_goals (
          id, user_id, created_at, updated_at, is_deleted, sync_status,
          calorie_goal, water_goal, sleep_goal, body_weight_kg
        ) VALUES (
          'g-old', 'u1', $ts, $ts, 0, 'synced',
          2100, 9, 7.5, 68.0
        );
      ''');

      final db = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(db.close);

      final goal = await db.userGoalsDao.getById('g-old');
      expect(goal, isNotNull);
      expect(goal!.calorieGoal, 2100);
      expect(goal.onboardingDone, isFalse);
      expect(goal.proteinGoalG, isNull);

      final bmRepo = BodyMetricsRepository(db.bodyMetricsDao);
      final res = await bmRepo.logWeight(
        userId: 'u1',
        weightKg: 68.0,
        loggedAt: DateTime(2026, 12, 3, 8, 0),
      );
      expect(res.isSuccess, isTrue);
    });
  });

  group('Onboarding, Router, and Weight chart widget tests', () {
    testWidgets('onboarding step validation and plan step calculation',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: const OnboardingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Welcome
      expect(find.text('Welcome to DailyVita'), findsOneWidget);
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      // Step 2: About you — invalid birth year
      expect(find.text('About you'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 1998'),
        '2022',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Age must be between 13 and 100'), findsOneWidget);

      // Valid values -> Step 3
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 1998'),
        '1998',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 3: Goal & activity
      expect(find.text('Your goal & activity'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 4: Your plan shows calculated values & disclaimer
      expect(find.text('Your plan'), findsOneWidget);
      expect(find.text('Estimates only, not medical advice'), findsOneWidget);
      expect(find.text('Start my journey'), findsOneWidget);
    });

    testWidgets('Skip for now saves onboardingDone=true and navigates to /home',
        (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final goalsRepo = GoalsRepository(UserGoalsDao(db));
      final mockUser = _MockUser();
      final mockSync = _MockSyncService();
      when(() => mockUser.uid).thenReturn('u1');
      when(() => mockUser.displayName).thenReturn('Alex');
      when(() => mockUser.email).thenReturn('alex@example.com');
      when(() => mockSync.syncNow()).thenAnswer((_) async {});
      when(() => mockSync.dispose()).thenAnswer((_) async {});
      when(() => mockSync.state).thenReturn(const SyncState());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            syncServiceProvider.overrideWithValue(mockSync),
            authStateProvider.overrideWith((ref) => Stream.value(mockUser)),
            currentUserIdProvider.overrideWithValue('u1'),
            goalsRepositoryProvider.overrideWithValue(goalsRepo),
            profileGoalsProvider.overrideWith((ref) => Stream.value(null)),
            profileBodyMetricsProvider
                .overrideWith((ref) => Stream.value(const <BodyMetric>[])),
          ],
          child: const DailyVitaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // New user with onboardingDone=false is sent to /onboarding
      expect(find.text('Welcome to DailyVita'), findsOneWidget);

      await tester.tap(find.text('Skip for now'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      final saved = await tester.runAsync(
        () => db.userGoalsDao.watchUserGoal('u1').first,
      );
      expect(saved?.onboardingDone, isTrue);
    });

    testWidgets('ProgressScreen renders Weight chart when weight is logged',
        (tester) async {
      final now = DateTime(2026, 12, 3, 9, 0);
      final progressState = ProgressViewModel.buildState(
        range: ProgressRange.week,
        metric: ProgressMetric.calories,
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        exercises: const [],
        moods: const [],
        goals: null,
        bodyMetrics: [
          BodyMetric(
            id: 'bm1',
            userId: 'u1',
            weightKg: 72.0,
            loggedAt: now.subtract(const Duration(days: 2)),
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.synced,
          ),
          BodyMetric(
            id: 'bm2',
            userId: 'u1',
            weightKg: 71.5,
            loggedAt: now,
            createdAt: now,
            updatedAt: now,
            isDeleted: false,
            syncStatus: SyncStatus.synced,
          ),
        ],
        now: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            progressStateProvider
                .overrideWith((ref) => Stream.value(progressState)),
            profileBodyMetricsProvider
                .overrideWith((ref) => Stream.value(progressState.weightEntries)),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ProgressScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Weight'), 200);
      expect(find.text('Weight'), findsOneWidget);
      expect(find.text('Goal: Track weight'), findsOneWidget);
    });
  });
}
