import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/daos/set_logs_dao.dart';
import 'package:daily_vita/data/local/daos/workout_dao.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/set_log_model.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/exercise_type.dart';
import 'package:daily_vita/domain/workout_session_calculator.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/workouts/workout_session_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_session_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sqlite3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WorkoutSessionCalculator unit tests', () {
    test('Epley 1RM handles 1 rep, multiple reps, and zero/negative guards', () {
      expect(WorkoutSessionCalculator.epley1RM(100, 1), 100.0);
      expect(WorkoutSessionCalculator.epley1RM(100, 10), closeTo(133.33, 0.01));
      expect(WorkoutSessionCalculator.epley1RM(0, 10), 0.0);
      expect(WorkoutSessionCalculator.epley1RM(80, 0), 0.0);
    });

    test('PR detection works for strength, bodyweight, distance, and timed', () {
      const strengthBest = ExerciseBest(maxWeightKg: 80, max1RM: 100);
      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.strength,
          previousBest: strengthBest,
          reps: 5,
          weightKg: 85,
        ),
        isTrue,
      );
      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.strength,
          previousBest: strengthBest,
          reps: 5,
          weightKg: 70,
        ),
        isFalse,
      );

      const bwBest = ExerciseBest(maxReps: 15);
      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.bodyweight,
          previousBest: bwBest,
          reps: 18,
        ),
        isTrue,
      );
      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.bodyweight,
          previousBest: bwBest,
          reps: 12,
        ),
        isFalse,
      );

      const distBest = ExerciseBest(maxDistanceKm: 5.0, bestPaceSecPerKm: 360);
      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.distance,
          previousBest: distBest,
          distanceKm: 6.0,
          durationSec: 2400,
        ),
        isTrue,
      );
      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.distance,
          previousBest: distBest,
          distanceKm: 5.0,
          durationSec: 1600, // 320 s/km < 360 s/km
        ),
        isTrue,
      );

      expect(
        WorkoutSessionCalculator.isPersonalBest(
          type: ExerciseType.timed,
          previousBest: const ExerciseBest(),
          durationSec: 120,
        ),
        isFalse,
      );
    });

    test('computes session volume, distance, PRs, and calorie estimate', () {
      final totalsNoWeight = WorkoutSessionCalculator.computeSessionTotals(
        elapsedSec: 1800,
        completedSets: const [
          CompletedSetData(
            exerciseType: ExerciseType.strength,
            reps: 10,
            weightKg: 60,
            isPersonalBest: true,
          ),
          CompletedSetData(
            exerciseType: ExerciseType.strength,
            reps: 8,
            weightKg: 60,
          ),
          CompletedSetData(
            exerciseType: ExerciseType.distance,
            distanceKm: 2.5,
            durationSec: 600,
          ),
        ],
        bodyWeightKg: null,
        workoutTypeName: 'strength',
      );
      expect(totalsNoWeight.totalVolumeKg, 1080.0);
      expect(totalsNoWeight.setsCompleted, 3);
      expect(totalsNoWeight.totalDistanceKm, 2.5);
      expect(totalsNoWeight.prCount, 1);
      expect(totalsNoWeight.estimatedCalories, isNull);

      final totalsWithWeight = WorkoutSessionCalculator.computeSessionTotals(
        elapsedSec: 1800,
        completedSets: const [
          CompletedSetData(
            exerciseType: ExerciseType.strength,
            reps: 10,
            weightKg: 60,
          ),
        ],
        bodyWeightKg: 70,
        workoutTypeName: 'strength',
      );
      expect(totalsWithWeight.estimatedCalories, isNotNull);
    });

    test('RestTimerState ticks, adjusts +/-15s, skips, and signals finish', () {
      var timer = const RestTimerState().start(seconds: 30);
      expect(timer.isActive, isTrue);
      expect(timer.remainingSec, 30);

      timer = timer.adjust(15);
      expect(timer.remainingSec, 45);
      timer = timer.adjust(-15);
      expect(timer.remainingSec, 30);

      for (var i = 0; i < 29; i++) {
        final tick = timer.tick();
        expect(tick.finished, isFalse);
        timer = tick.state;
      }
      final finalTick = timer.tick();
      expect(finalTick.finished, isTrue);
      expect(finalTick.state.isActive, isFalse);

      final skipped = const RestTimerState().start().skip();
      expect(skipped.isActive, isFalse);
    });

    test('SessionPersistenceCodec restores startedAt and completed sets', () {
      final startedAt = DateTime(2026, 12, 4, 7, 30);
      final encoded = SessionPersistenceCodec.encode(
        startedAt: startedAt,
        exercises: [
          SessionExerciseState(
            exercise: WorkoutExercise(
              id: 'ex1',
              userId: 'u1',
              workoutId: 'w1',
              name: 'Bench Press',
              exerciseType: ExerciseType.strength,
              sets: 3,
              reps: 10,
              weightKg: 60,
              orderIndex: 0,
              createdAt: startedAt,
              updatedAt: startedAt,
              isDeleted: false,
              syncStatus: SyncStatus.synced,
            ),
            sets: const [
              SessionSetRowState(
                setIndex: 0,
                repsText: '10',
                weightText: '65',
                completed: true,
                isPersonalBest: true,
              ),
            ],
          ),
        ],
      );

      final decoded = SessionPersistenceCodec.decode(encoded);
      expect(decoded, isNotNull);
      expect(decoded!.startedAt, startedAt);
      expect(decoded.setsByExerciseId['ex1']?.first['completed'], isTrue);
      expect(decoded.setsByExerciseId['ex1']?.first['weightText'], '65');
    });

    test('validates set entries per exercise type', () {
      expect(
        WorkoutSessionCalculator.validateSetEntry(
          type: ExerciseType.strength,
          reps: 0,
          weightKg: 60,
        ),
        isNotNull,
      );
      expect(
        WorkoutSessionCalculator.validateSetEntry(
          type: ExerciseType.strength,
          reps: 10,
          weightKg: 60,
        ),
        isNull,
      );
      expect(
        WorkoutSessionCalculator.validateSetEntry(
          type: ExerciseType.distance,
          distanceKm: 0,
          durationSec: 300,
        ),
        isNotNull,
      );
      expect(
        WorkoutSessionCalculator.validateSetEntry(
          type: ExerciseType.timed,
          durationSec: 0,
        ),
        isNotNull,
      );
    });
  });

  group('SetLogModel, v4->v5 migration, and atomic saveWorkoutSession', () {
    test('SetLogModel round-trips toMap/fromMap', () {
      final now = DateTime(2026, 12, 4, 8, 0);
      final model = SetLogModel(
        id: 'sl1',
        userId: 'u1',
        workoutId: 'w1',
        exerciseId: 'ex1',
        setIndex: 0,
        reps: 10,
        weightKg: 62.5,
        isPersonalBest: true,
        completedAt: now,
        createdAt: now,
        updatedAt: now,
      );
      final decoded = SetLogModel.fromMap(model.toMap());
      expect(decoded.weightKg, 62.5);
      expect(decoded.isPersonalBest, isTrue);
    });

    test('migrates v4 database to v5 creating set_logs', () async {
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
        PRAGMA user_version = 4;
      ''');

      final db = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(db.close);

      final logs = await db.setLogsDao.watchForUser('u1').first;
      expect(logs, isEmpty);
    });

    test('saveWorkoutSession updates workout and inserts set logs atomically',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WorkoutRepository(
        WorkoutDao(db),
        setLogsDao: SetLogsDao(db),
      );

      final now = DateTime(2026, 12, 4, 8, 0);
      await db.workoutDao.insertWorkout(
        WorkoutsCompanion.insert(
          id: 'w1',
          userId: 'u1',
          name: 'Push Day',
          type: WorkoutType.strength,
          durationMin: 30,
          performedAt: now.subtract(const Duration(days: 2)),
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
          sets: const Value(2),
          reps: const Value(10),
          weightKg: const Value(60),
          createdAt: now,
          updatedAt: now,
        ),
      );

      final workout = await repo.getWorkoutById('w1');
      final res = await repo.saveWorkoutSession(
        workout: workout!,
        performedAt: now,
        durationMin: 42,
        completedSets: [
          SessionSetInput(
            exerciseId: 'ex1',
            setIndex: 0,
            reps: 10,
            weightKg: 65,
            isPersonalBest: true,
            completedAt: now,
          ),
        ],
      );
      expect(res.isSuccess, isTrue);

      final updated = await repo.getWorkoutById('w1');
      expect(updated?.durationMin, 42);
      final logs = await db.setLogsDao.watchForWorkout('u1', 'w1').first;
      expect(logs.length, 1);
      expect(logs.first.weightKg, 65.0);
    });
  });

  group('WorkoutSessionScreen widget tests', () {
    Future<AppDatabase> seedDb() async {
      final db = AppDatabase(NativeDatabase.memory());
      final now = DateTime(2026, 12, 4, 7, 0);
      await db.workoutDao.insertWorkout(
        WorkoutsCompanion.insert(
          id: 'w-prev',
          userId: 'u1',
          name: 'Previous Push',
          type: WorkoutType.strength,
          durationMin: 35,
          performedAt: now.subtract(const Duration(days: 3)),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.workoutDao.insertExercise(
        WorkoutExercisesCompanion.insert(
          id: 'ex-prev',
          userId: 'u1',
          workoutId: 'w-prev',
          name: 'Bench Press',
          sets: const Value(1),
          reps: const Value(10),
          weightKg: const Value(60),
          createdAt: now,
          updatedAt: now,
        ),
      );
      await db.setLogsDao.upsertSetLog(
        SetLogsCompanion.insert(
          id: 'sl-prev',
          userId: 'u1',
          workoutId: 'w-prev',
          exerciseId: 'ex-prev',
          setIndex: 0,
          reps: const Value(10),
          weightKg: const Value(60),
          completedAt: now.subtract(const Duration(days: 3)),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await db.workoutDao.insertWorkout(
        WorkoutsCompanion.insert(
          id: 'w1',
          userId: 'u1',
          name: 'Push Day',
          type: WorkoutType.strength,
          durationMin: 30,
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
          sets: const Value(1),
          reps: const Value(10),
          weightKg: const Value(60),
          createdAt: now,
          updatedAt: now,
        ),
      );
      return db;
    }

    testWidgets(
      'shows Previous values, starts rest timer & New PR chip on heavier set, Finish shows summary, Discard saves nothing',
      (tester) async {
        final db = await seedDb();
        addTearDown(db.close);
        final repo = WorkoutRepository(
          WorkoutDao(db),
          setLogsDao: SetLogsDao(db),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWithValue('u1'),
              workoutRepositoryProvider.overrideWithValue(repo),
              profileGoalsProvider.overrideWith((_) => Stream.value(null)),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WorkoutSessionScreen(workoutId: 'w1'),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Previous column shows last session's 10 x 60 kg
        expect(find.text('10 × 60 kg'), findsOneWidget);

        // Enter heavier weight (70 kg) and complete set
        await tester.enterText(
          find.widgetWithText(TextFormField, '60'),
          '70',
        );
        await tester.tap(find.bySemanticsLabel('Complete set 1'));
        await tester.pump();

        // Rest timer bar and New PR chip appear
        expect(find.textContaining('Rest 01:'), findsOneWidget);
        expect(find.text('New PR'), findsOneWidget);

        // Leaving asks for confirmation
        await tester.tap(find.byTooltip('Close session'));
        await tester.pumpAndSettle();
        expect(find.text('Discard workout session?'), findsOneWidget);
        await tester.tap(find.text('Keep going'));
        await tester.pumpAndSettle();

        // Tap Finish -> Summary view
        await tester.tap(find.text('Finish'));
        await tester.pumpAndSettle();
        expect(find.text('Workout summary'), findsOneWidget);
        expect(find.text('Save workout'), findsOneWidget);

        // Tap Discard -> saves nothing to DB
        await tester.tap(find.text('Discard'));
        await tester.pump();
        final logs = await tester.runAsync(
          () => db.setLogsDao.watchForWorkout('u1', 'w1').first,
        );
        expect(logs, isEmpty);
      },
    );
  });
}
