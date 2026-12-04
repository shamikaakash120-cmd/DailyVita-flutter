import 'package:daily_vita/core/constants/exercise_library.dart';
import 'package:daily_vita/core/constants/workout_templates.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/utils/units_formatter.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/exercise_type.dart';
import 'package:daily_vita/domain/services/badge_service.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/workouts/weekly_plan_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_form_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_list_view_model.dart';
import 'package:daily_vita/presentation/workouts/workouts_screen.dart';
import 'package:daily_vita/presentation/workouts/widgets/exercise_editor_sheet.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

class MockUser extends Mock implements User {}

void main() {
  group('ExerciseType metrics, validation & summaries', () {
    test('formats summaries for all 4 exercise types', () {
      expect(
        ExerciseMetrics.formatSummary(
          type: ExerciseType.strength,
          sets: 4,
          reps: 8,
          weightKg: 60,
        ),
        '4 sets x 8 reps, 60 kg',
      );
      expect(
        ExerciseMetrics.formatSummary(
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 15,
        ),
        '3 sets x 15 reps, Bodyweight',
      );
      expect(
        ExerciseMetrics.formatSummary(
          type: ExerciseType.bodyweight,
          sets: 3,
          reps: 12,
          addedWeightKg: 10,
        ),
        '3 sets x 12 reps, Bodyweight + 10 kg',
      );
      expect(
        ExerciseMetrics.formatSummary(
          type: ExerciseType.distance,
          distanceKm: 5.0,
          durationMin: 32,
        ),
        '5.0 km in 32 min, 6:24 /km',
      );
      expect(
        ExerciseMetrics.formatSummary(
          type: ExerciseType.timed,
          durationMin: 20,
        ),
        '20 min',
      );
      expect(
        ExerciseMetrics.formatSummary(
          type: ExerciseType.timed,
          sets: 3,
          durationMin: 3,
          holdSeconds: 60,
        ),
        '3 x 60 s hold',
      );
    });

    test('pace and speed guard against zero and format accurately', () {
      expect(ExerciseMetrics.paceMinPerKm(0, 30), isNull);
      expect(ExerciseMetrics.speedKmPerHour(0, 30), isNull);
      expect(ExerciseMetrics.formatPace(0, 30), '');
      expect(ExerciseMetrics.formatPace(5.0, 32.0), '6:24 /km');
      expect(ExerciseMetrics.speedKmPerHour(10.0, 60.0), 10.0);
    });

    test('validates bounds and rejects extreme values', () {
      expect(
        ExerciseMetrics.validate(
          type: ExerciseType.distance,
          distanceKm: 0,
          durationMin: 30,
        ),
        isNotNull,
      );
      expect(
        ExerciseMetrics.validate(
          type: ExerciseType.distance,
          distanceKm: 999,
          durationMin: 30,
        ),
        isNotNull,
      );
      expect(
        ExerciseMetrics.validate(
          type: ExerciseType.distance,
          distanceKm: 5.0,
          durationMin: 32.0,
        ),
        isNull,
      );
      expect(
        ExerciseMetrics.validate(
          type: ExerciseType.timed,
          durationMin: 900,
        ),
        isNotNull,
      );
    });

    test('UnitsFormatter formats distance and pace in km and mi', () {
      expect(
        UnitsFormatter.formatDistanceDecimal(5.0, DistanceUnit.km),
        '5.0 km',
      );
      expect(
        UnitsFormatter.formatDistanceDecimal(5.0, DistanceUnit.mi),
        '3.1 mi',
      );
      expect(
        UnitsFormatter.formatPace(5.0, 32.0, DistanceUnit.km),
        '6:24 /km',
      );
      expect(
        UnitsFormatter.formatPace(5.0, 32.0, DistanceUnit.mi),
        '10:18 /mi',
      );
    });
  });

  group('CalorieEstimateService & Templates & Badges', () {
    test('returns null when bodyWeightKg is unset and estimates with MET when set',
        () {
      expect(
        CalorieEstimateService.estimateCalories(
          bodyWeightKg: null,
          durationMin: 30,
          met: 9.8,
        ),
        isNull,
      );
      final kcal = CalorieEstimateService.estimateCalories(
        bodyWeightKg: 70,
        durationMin: 30,
        met: CalorieEstimateService.metFor(name: 'Running'),
      );
      expect(kcal, 343);
    });

    test('every workout template exercise exists in library and validates', () {
      expect(WorkoutTemplates.all.length, 6);
      for (final template in WorkoutTemplates.all) {
        expect(template.exercises, isNotEmpty);
        for (final ex in template.exercises) {
          expect(
            ExerciseLibrary.findByName(ex.name),
            isNotNull,
            reason: '${ex.name} should exist in ExerciseLibrary',
          );
          expect(
            ExerciseMetrics.validate(
              type: ex.type,
              sets: ex.sets,
              reps: ex.reps,
              weightKg: ex.weightKg,
              addedWeightKg: ex.addedWeightKg,
              distanceKm: ex.distanceKm,
              durationMin: ex.durationMin,
              holdSeconds: ex.holdSeconds,
            ),
            isNull,
            reason: '${ex.name} in ${template.title} should be valid',
          );
        }
      }
    });

    test('BadgeService evaluates First 5K and Flexible badges', () {
      const service = BadgeService();
      final badges = service.evaluate(
        const BadgeStats(
          workoutCount: 1,
          bestStreak: 1,
          waterGoalDays: 0,
          moodEntryCount: 0,
          mealLoggedDays: 0,
          maxScore: 50,
          maxDistanceKm: 5.2,
          timedTenMinCount: 5,
        ),
      );
      expect(
        badges.firstWhere((b) => b.id == BadgeIds.first5k).isUnlocked,
        isTrue,
      );
      expect(
        badges.firstWhere((b) => b.id == BadgeIds.flexible).isUnlocked,
        isTrue,
      );
    });
  });

  group('Drift v1 to v2 migration', () {
    test('migrates v1 workout_exercises rows to strength type', () async {
      final executor = NativeDatabase.memory(
        setup: (rawDb) {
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
          ''');
          rawDb.execute('''
            CREATE TABLE workout_exercises (
              id TEXT NOT NULL PRIMARY KEY,
              user_id TEXT NOT NULL,
              workout_id TEXT NOT NULL,
              name TEXT NOT NULL,
              sets INTEGER NOT NULL,
              reps INTEGER NOT NULL,
              weight_kg REAL NOT NULL DEFAULT 0,
              order_index INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              is_deleted INTEGER NOT NULL DEFAULT 0,
              sync_status TEXT NOT NULL DEFAULT 'pending'
            );
          ''');
          rawDb.execute('''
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
          ''');
          rawDb.execute('''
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
          ''');
          rawDb.execute('''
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
          ''');
          rawDb.execute('''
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
          ''');
          rawDb.execute('''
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
          ''');
          rawDb.execute('''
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
          ''');
          final ts = DateTime(2026, 12, 1).millisecondsSinceEpoch ~/ 1000;
          rawDb.execute(
            "INSERT INTO workout_exercises (id, user_id, workout_id, name, sets, reps, weight_kg, order_index, created_at, updated_at) "
            "VALUES ('ex1', 'u1', 'w1', 'Bench Press', 4, 8, 60.0, 0, $ts, $ts)",
          );
          rawDb.execute('PRAGMA user_version = 1;');
        },
      );

      final db = AppDatabase(executor);
      addTearDown(db.close);

      final rows = await db.workoutDao.watchExercisesForUser('u1').first;
      expect(rows.length, 1);
      expect(rows.first.name, 'Bench Press');
      expect(rows.first.exerciseType, ExerciseType.strength);
      expect(rows.first.distanceKm, isNull);
    });
  });

  group('Adaptive ExerciseEditorSheet, Templates & Workout Log widget tests', () {
    late MockWorkoutRepository mockWorkouts;
    late MockUser mockUser;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      mockWorkouts = MockWorkoutRepository();
      mockUser = MockUser();
      when(() => mockUser.uid).thenReturn('u1');
      when(() => mockUser.displayName).thenReturn('Alex');
    });

    testWidgets('Distance mode hides sets/reps/weight, shows live pace & validates distance 0',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: ExerciseEditorSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Distance'));
      await tester.pumpAndSettle();

      expect(find.text('Distance (km)'), findsOneWidget);
      expect(find.text('Duration (min)'), findsOneWidget);
      expect(find.text('Sets'), findsNothing);
      expect(find.text('Reps'), findsNothing);
      expect(find.text('Weight (kg)'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Running'),
        'Morning Run',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 5.0'),
        '5.0',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '1-1440'),
        '32',
      );
      await tester.pump();

      expect(find.text('Pace: 6:24 /km'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 5.0'),
        '0',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Distance must be between 0.1 and 500 km'), findsOneWidget);
    });

    testWidgets('Bodyweight mode hides required weight field', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: ExerciseEditorSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bodyweight'));
      await tester.pumpAndSettle();

      expect(find.text('Weight (kg)'), findsNothing);
      expect(
        find.text('Leave empty to use your body weight only'),
        findsOneWidget,
      );
    });

    testWidgets('Start from a template pre-fills exercises on WorkoutFormScreen',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider.overrideWith((_) => Stream.value(mockUser)),
            currentUserIdProvider.overrideWithValue('u1'),
            workoutRepositoryProvider.overrideWithValue(mockWorkouts),
            profileGoalsProvider.overrideWith(
              (_) => Stream<UserGoal?>.value(null),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WorkoutFormScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start from a template'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Evening Run'));
      await tester.pumpAndSettle();

      expect(find.text('Running'), findsOneWidget);
      expect(find.text('5.0 km in 30 min, 6:00 /km'), findsOneWidget);
    });

    testWidgets('Workout Log card shows "5.0 km in 32 min" for a run',
        (tester) async {
      final now = DateTime.now();
      final item = WorkoutListItem(
        workout: Workout(
          id: 'w1',
          userId: 'u1',
          name: 'Evening Run',
          type: WorkoutType.cardio,
          durationMin: 32,
          performedAt: now,
          isRoutine: false,
          createdAt: now,
          updatedAt: now,
          syncStatus: SyncStatus.pending,
          isDeleted: false,
        ),
        exerciseCount: 1,
        totalSets: 0,
        totalDistanceKm: 5.0,
        distanceDurationMin: 32.0,
        hasDistance: true,
        hasSets: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider.overrideWith((_) => Stream.value(mockUser)),
            currentUserIdProvider.overrideWithValue('u1'),
            workoutListProvider.overrideWith((_) => Stream.value([item])),
            routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WorkoutsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Evening Run'), findsOneWidget);
      expect(find.textContaining('5.0 km in 32 min'), findsOneWidget);
    });
  });
}
