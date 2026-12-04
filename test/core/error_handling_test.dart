import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:daily_vita/core/errors/app_exception.dart';
import 'package:daily_vita/core/errors/error_mapper.dart';
import 'package:daily_vita/core/errors/error_messages.dart';
import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/utils/app_logger.dart';
import 'package:daily_vita/core/widgets/offline_banner.dart';
import 'package:daily_vita/core/widgets/vita_error_fallback.dart';
import 'package:daily_vita/core/widgets/vita_error_view.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/daos/meals_dao.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/meal_model.dart';
import 'package:daily_vita/data/models/workout_exercise_model.dart';
import 'package:daily_vita/data/remote/firestore_body_metric_source.dart';
import 'package:daily_vita/data/remote/firestore_goals_source.dart';
import 'package:daily_vita/data/remote/firestore_habit_completion_source.dart';
import 'package:daily_vita/data/remote/firestore_meal_source.dart';
import 'package:daily_vita/data/remote/firestore_mood_entry_source.dart';
import 'package:daily_vita/data/remote/firestore_set_log_source.dart';
import 'package:daily_vita/data/remote/firestore_sleep_log_source.dart';
import 'package:daily_vita/data/remote/firestore_water_log_source.dart';
import 'package:daily_vita/data/remote/firestore_workout_exercise_source.dart';
import 'package:daily_vita/data/remote/firestore_workout_source.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/exercise_type.dart';
import 'package:daily_vita/domain/insight_service.dart';
import 'package:daily_vita/domain/meal_nutrition_scaler.dart';
import 'package:daily_vita/domain/services/wellness_score_service.dart';
import 'package:daily_vita/presentation/nutrition/meal_form_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_form_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_session_screen.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockWorkoutSource extends Mock implements FirestoreWorkoutSource {}

class _MockExerciseSource extends Mock
    implements FirestoreWorkoutExerciseSource {}

class _MockMealSource extends Mock implements FirestoreMealSource {}

class _MockWaterSource extends Mock implements FirestoreWaterLogSource {}

class _MockSleepSource extends Mock implements FirestoreSleepLogSource {}

class _MockMoodSource extends Mock implements FirestoreMoodEntrySource {}

class _MockHabitSource extends Mock implements FirestoreHabitCompletionSource {}

class _MockGoalsSource extends Mock implements FirestoreGoalsSource {}

class _MockBodyMetricSource extends Mock implements FirestoreBodyMetricSource {}

class _MockSetLogSource extends Mock implements FirestoreSetLogSource {}

class _MockConnectivity extends Mock implements Connectivity {}

class _MockMealRepository extends Mock implements MealRepository {}

class _MockWorkoutRepository extends Mock implements WorkoutRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(MealType.breakfast);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLogger.instance.clear();
  });

  group('ErrorMapper & Result unit tests', () {
    test('maps every exception type to the right AppFailure', () {
      expect(
        ErrorMapper.map(const SocketException('offline')),
        isA<NetworkFailure>(),
      );
      expect(ErrorMapper.map(TimeoutException('slow')), isA<TimeoutFailure>());
      expect(
        ErrorMapper.map(const FormatException('bad')),
        isA<ValidationFailure>(),
      );
      expect(
        ErrorMapper.map(InvalidDataException('bad row')),
        isA<StorageFailure>(),
      );
      expect(ErrorMapper.map(Exception('other')), isA<UnknownFailure>());

      // FirebaseAuthException mappings
      final rateLimit = ErrorMapper.map(
        FirebaseAuthException(code: 'too-many-requests'),
      );
      expect(rateLimit, isA<AuthFailure>());
      expect(rateLimit.retryable, isFalse);
      expect(rateLimit.message, ErrorMessages.rateLimited);

      final expired = ErrorMapper.map(
        FirebaseAuthException(code: 'user-token-expired'),
      );
      expect(expired, isA<AuthFailure>());
      expect(expired.message, ErrorMessages.sessionExpired);

      expect(
        ErrorMapper.map(FirebaseAuthException(code: 'network-request-failed')),
        isA<NetworkFailure>(),
      );

      // FirebaseException mappings
      expect(
        ErrorMapper.map(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
        isA<PermissionFailure>(),
      );
      expect(
        ErrorMapper.map(
          FirebaseException(plugin: 'cloud_firestore', code: 'unauthenticated'),
        ),
        isA<AuthFailure>(),
      );
      expect(
        ErrorMapper.map(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        ),
        isA<NetworkFailure>(),
      );
      expect(
        ErrorMapper.map(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'deadline-exceeded',
          ),
        ),
        isA<TimeoutFailure>(),
      );
      expect(
        ErrorMapper.map(
          FirebaseException(plugin: 'cloud_firestore', code: 'not-found'),
        ),
        isA<NotFoundFailure>(),
      );
      expect(
        ErrorMapper.map(
          FirebaseException(plugin: 'cloud_firestore', code: 'already-exists'),
        ),
        isA<ConflictFailure>(),
      );
      expect(
        ErrorMapper.map(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'resource-exhausted',
          ),
        ),
        isA<SyncFailure>(),
      );
    });

    test('Result exposes dataOrNull, errorOrNull, and when', () {
      const ok = Success<int>(42);
      expect(ok.isSuccess, isTrue);
      expect(ok.dataOrNull, 42);
      expect(ok.errorOrNull, isNull);
      expect(ok.when(success: (v) => v + 1, failure: (_) => 0), 43);

      const fail = Failure<int>(ValidationFailure('Invalid'));
      expect(fail.isFailure, isTrue);
      expect(fail.dataOrNull, isNull);
      expect(fail.errorOrNull?.message, 'Invalid');
      expect(
        fail.when(success: (_) => '', failure: (e) => e.message),
        'Invalid',
      );
    });

    test('AppLogger redacts emails and tokens and caps at 100 entries', () {
      for (var i = 0; i < 120; i++) {
        AppLogger.instance.info(
          'Test',
          'User user$i@example.com with Bearer secretToken123',
        );
      }
      expect(AppLogger.instance.entries, hasLength(100));
      expect(
        AppLogger.instance.entries.last.message,
        contains('[REDACTED_EMAIL]'),
      );
      expect(
        AppLogger.instance.entries.last.message,
        contains('[REDACTED_TOKEN]'),
      );
    });
  });

  group('Tolerant mappers & division-by-zero guards', () {
    test('mappers handle malformed maps without crashing', () {
      final meal = MealModel.fromMap(<String, dynamic>{
        'id': 'm1',
        'userId': 'u1',
        'name': 'Malformed Meal',
        'mealType': 'unknown_type',
        'calories': '350',
        'proteinG': double.nan,
        'carbsG': double.infinity,
        'fatG': '12.5',
        'quantityAmount': '150',
        'quantityUnit': 'weird_unit',
        // missing updatedAt / createdAt / loggedAt
      });

      expect(meal.calories, 350);
      expect(meal.proteinG, 0.0);
      expect(meal.carbsG, 0.0);
      expect(meal.fatG, 12.5);
      expect(meal.quantityUnit, MealQuantityUnit.g);
      expect(meal.mealType, MealType.snack);

      final ex = WorkoutExerciseModel.fromMap(<String, dynamic>{
        'id': 'e1',
        'userId': 'u1',
        'workoutId': 'w1',
        'name': 'Push',
        'exerciseType': 'nonexistent',
        'sets': '3',
        'reps': '10',
        'weightKg': double.nan,
      });
      expect(ex.exerciseType, ExerciseType.strength);
      expect(ex.sets, 3);
      expect(ex.weightKg, 0.0);
    });

    test('calculators guard against zero goals and invalid amounts', () {
      const scoreService = WellnessScoreService();
      final breakdown = scoreService.calculateBreakdown(
        const DailyWellnessInput(
          caloriesConsumed: 500,
          calorieGoal: 0,
          waterGlasses: 4,
          waterGoal: 0,
          workoutDone: false,
          sleepHours: 7,
          sleepGoal: 0,
          moodLogged: false,
        ),
      );
      expect(breakdown.total, 0);

      final scaled = MealNutritionScaler.scalePer100(
        amount: 0,
        caloriesPer100: 100,
        proteinPer100: 10,
        carbsPer100: 10,
        fatPer100: 5,
      );
      expect(scaled.calories, 0);

      final summary = const InsightService().buildFromRaw(
        now: DateTime(2026, 12, 4),
        meals: const [],
        waterLogs: const [],
        sleepLogs: const [],
        workouts: const [],
        moods: const [],
        goals: null,
      );
      expect(summary.hasEnoughData, isFalse);
    });
  });

  group('SyncService retry, backoff, and session expiry unit tests', () {
    late AppDatabase db;
    late _MockMealSource mealSource;
    late _MockWorkoutSource workoutSource;
    late _MockExerciseSource exerciseSource;
    late _MockWaterSource waterSource;
    late _MockSleepSource sleepSource;
    late _MockMoodSource moodSource;
    late _MockHabitSource habitSource;
    late _MockGoalsSource goalsSource;
    late _MockBodyMetricSource bodyMetricSource;
    late _MockSetLogSource setLogSource;
    late _MockConnectivity connectivity;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      mealSource = _MockMealSource();
      workoutSource = _MockWorkoutSource();
      exerciseSource = _MockExerciseSource();
      waterSource = _MockWaterSource();
      sleepSource = _MockSleepSource();
      moodSource = _MockMoodSource();
      habitSource = _MockHabitSource();
      goalsSource = _MockGoalsSource();
      bodyMetricSource = _MockBodyMetricSource();
      setLogSource = _MockSetLogSource();
      connectivity = _MockConnectivity();

      when(() => connectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);
      when(() => workoutSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => exerciseSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => mealSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => waterSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => sleepSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => moodSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => habitSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => goalsSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => bodyMetricSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
      when(() => setLogSource.fetchChangedSince(any(), any()))
          .thenAnswer((_) async => const []);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'retries with exponential backoff up to 5 attempts and continues',
      () async {
        final mealRepo = MealRepository(MealsDao(db));
        await mealRepo.addMeal(
          userId: 'u1',
          name: 'Rice',
          mealType: MealType.lunch,
          calories: 400,
          loggedAt: DateTime(2026, 12, 4, 12),
        );

        final delays = <Duration>[];
        when(() => mealSource.upsert(any()))
            .thenThrow(const SocketException('offline'));

        final sync = SyncService(
          database: db,
          workoutSource: workoutSource,
          exerciseSource: exerciseSource,
          mealSource: mealSource,
          waterSource: waterSource,
          sleepSource: sleepSource,
          moodSource: moodSource,
          habitSource: habitSource,
          goalsSource: goalsSource,
          bodyMetricSource: bodyMetricSource,
          setLogSource: setLogSource,
          currentUserId: () => 'u1',
          connectivity: connectivity,
          delay: (d) async => delays.add(d),
        );

        await sync.syncNow();

        verify(() => mealSource.upsert(any())).called(5);
        expect(delays, [
          const Duration(milliseconds: 400),
          const Duration(milliseconds: 800),
          const Duration(milliseconds: 1600),
          const Duration(milliseconds: 3200),
        ]);
        expect(sync.state.status, SyncStatusPhase.error);
        expect(sync.state.failedCount, 1);
      },
    );

    test(
      'sets sessionExpired and stops syncing on unauthenticated error',
      () async {
        final mealRepo = MealRepository(MealsDao(db));
        await mealRepo.addMeal(
          userId: 'u1',
          name: 'Rice',
          mealType: MealType.lunch,
          calories: 400,
          loggedAt: DateTime(2026, 12, 4, 12),
        );

        when(() => mealSource.upsert(any())).thenThrow(
          FirebaseException(plugin: 'cloud_firestore', code: 'unauthenticated'),
        );

        final sync = SyncService(
          database: db,
          workoutSource: workoutSource,
          exerciseSource: exerciseSource,
          mealSource: mealSource,
          waterSource: waterSource,
          sleepSource: sleepSource,
          moodSource: moodSource,
          habitSource: habitSource,
          goalsSource: goalsSource,
          bodyMetricSource: bodyMetricSource,
          setLogSource: setLogSource,
          currentUserId: () => 'u1',
          connectivity: connectivity,
          delay: (_) async {},
        );

        await sync.syncNow();
        expect(sync.state.sessionExpired, isTrue);
        expect(sync.state.lastError, ErrorMessages.sessionExpired);
        // Local meal is preserved
        final meals = await mealRepo.getMealsForDay(
          'u1',
          DateTime(2026, 12, 4),
        );
        expect(meals, hasLength(1));
      },
    );
  });

  group('Error UI & Robustness widget tests', () {
    testWidgets('VitaErrorView renders message, Retry, and Go back', (
      tester,
    ) async {
      var retried = false;
      var wentBack = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: VitaErrorView(
              title: 'Not found',
              message: 'Workout not found.',
              onRetry: () => retried = true,
              onGoBack: () => wentBack = true,
            ),
          ),
        ),
      );

      expect(find.text('Not found'), findsOneWidget);
      expect(find.text('Workout not found.'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Go back'));
      expect(retried, isTrue);
      expect(wentBack, isTrue);
    });

    testWidgets('OfflineBanner appears when offline and hides when online', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [isOnlineProvider.overrideWithValue(false)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: OfflineBanner()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('You are offline. Changes will sync later.'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [isOnlineProvider.overrideWithValue(true)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: OfflineBanner()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('You are offline. Changes will sync later.'),
        findsNothing,
      );
    });

    testWidgets('VitaErrorFallback shows friendly message and Go to Home', (
      tester,
    ) async {
      var wentHome = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: VitaErrorFallback(onGoHome: () => wentHome = true),
        ),
      );

      expect(find.text('Something went wrong'), findsOneWidget);
      await tester.tap(find.text('Go to Home'));
      expect(wentHome, isTrue);
    });

    testWidgets(
      'WorkoutFormScreen with unknown id shows Not found and Go back',
      (tester) async {
        final mockWorkoutRepo = _MockWorkoutRepository();
        when(() => mockWorkoutRepo.getWorkoutById('unknown'))
            .thenAnswer((_) async => null);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workoutRepositoryProvider.overrideWithValue(mockWorkoutRepo),
              currentUserIdProvider.overrideWithValue('u1'),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WorkoutFormScreen(workoutId: 'unknown'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Not found'), findsOneWidget);
        expect(find.text('Workout not found.'), findsOneWidget);
        expect(find.text('Go back'), findsOneWidget);
      },
    );

    testWidgets(
      'MealFormScreen failed save keeps typed values and shows error',
      (tester) async {
        final mockMealRepo = _MockMealRepository();
        when(
          () => mockMealRepo.addMeal(
            userId: any(named: 'userId'),
            name: any(named: 'name'),
            mealType: any(named: 'mealType'),
            calories: any(named: 'calories'),
            proteinG: any(named: 'proteinG'),
            carbsG: any(named: 'carbsG'),
            fatG: any(named: 'fatG'),
            quantityAmount: any(named: 'quantityAmount'),
            quantityUnit: any(named: 'quantityUnit'),
            notes: any(named: 'notes'),
            loggedAt: any(named: 'loggedAt'),
          ),
        ).thenAnswer(
          (_) async => const Failure(StorageFailure('Could not save meal.')),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              mealRepositoryProvider.overrideWithValue(mockMealRepo),
              currentUserIdProvider.overrideWithValue('u1'),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const MealFormScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'Chicken Salad',
        );
        final calField = find.byType(TextFormField).at(2);
        await tester.ensureVisible(calField);
        await tester.enterText(calField, '420');
        await tester.tap(find.text('Save meal'));
        await tester.pumpAndSettle();

        expect(find.text('Could not save meal.'), findsOneWidget);
        expect(find.text('Chicken Salad'), findsOneWidget);
        expect(find.text('420'), findsOneWidget);
      },
    );

    testWidgets(
      'WorkoutSessionScreen with unknown id shows Not found and Go back',
      (tester) async {
        final mockWorkoutRepo = _MockWorkoutRepository();
        when(() => mockWorkoutRepo.getWorkoutById('unknown'))
            .thenAnswer((_) async => null);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workoutRepositoryProvider.overrideWithValue(mockWorkoutRepo),
              currentUserIdProvider.overrideWithValue('u1'),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const WorkoutSessionScreen(workoutId: 'unknown'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Not found'), findsOneWidget);
        expect(find.text('Go back'), findsOneWidget);
      },
    );
  });
}
