import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:daily_vita/app/app.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/firestore_mapper_utils.dart';
import 'package:daily_vita/data/remote/firestore_body_metric_source.dart';
import 'package:daily_vita/data/remote/firestore_custom_food_source.dart';
import 'package:daily_vita/data/remote/firestore_goals_source.dart';
import 'package:daily_vita/data/remote/firestore_habit_completion_source.dart';
import 'package:daily_vita/data/remote/firestore_meal_source.dart';
import 'package:daily_vita/data/remote/firestore_mood_entry_source.dart';
import 'package:daily_vita/data/remote/firestore_planned_meal_source.dart';
import 'package:daily_vita/data/remote/firestore_set_log_source.dart';
import 'package:daily_vita/data/remote/firestore_sleep_log_source.dart';
import 'package:daily_vita/data/remote/firestore_water_log_source.dart';
import 'package:daily_vita/data/remote/firestore_weekly_plan_source.dart';
import 'package:daily_vita/data/remote/firestore_workout_exercise_source.dart';
import 'package:daily_vita/data/remote/firestore_workout_source.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeUser extends Fake implements User {
  _FakeUser({required this.uid, this.email, this.displayName});

  @override
  final String uid;

  @override
  final String? email;

  @override
  String? displayName;

  @override
  Future<void> updateDisplayName(String? displayName) async {
    this.displayName = displayName;
  }

  @override
  Future<void> reload() async {}
}

class _FakeUserCredential extends Fake implements UserCredential {
  _FakeUserCredential(this.user);

  @override
  final User? user;
}

class _FakeFirebaseAuth extends Fake implements FirebaseAuth {
  final _controller = StreamController<User?>.broadcast();
  _FakeUser? _currentUser;

  @override
  User? get currentUser => _currentUser;

  @override
  Stream<User?> authStateChanges() async* {
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _currentUser = _FakeUser(uid: 'user-e2e', email: email);
    _controller.add(_currentUser);
    return _FakeUserCredential(_currentUser);
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _currentUser = _FakeUser(
      uid: 'user-e2e',
      email: email,
      displayName: 'Alex Runner',
    );
    _controller.add(_currentUser);
    return _FakeUserCredential(_currentUser);
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  void dispose() {
    _controller.close();
  }
}

class _InMemoryFirestore {
  final Map<String, Map<String, Map<String, dynamic>>> store = {};

  void put(String collection, String userId, Map<String, dynamic> data) {
    final key = 'users/$userId/$collection';
    store.putIfAbsent(key, () => {});
    store[key]![data['id'] as String] = Map<String, dynamic>.from(data);
  }

  List<Map<String, dynamic>> changedSince(
    String collection,
    String userId,
    DateTime since,
  ) {
    final key = 'users/$userId/$collection';
    final docs = store[key]?.values ?? const <Map<String, dynamic>>[];
    return docs.where((d) {
      final updated = FirestoreMapperUtils.parseTimestamp(d['updatedAt']);
      return updated.isAfter(since);
    }).toList();
  }
}

class _FakeConnectivity extends Fake implements Connectivity {
  bool online = true;
  final _controller = StreamController<List<ConnectivityResult>>.broadcast();

  void setOnline(bool value) {
    online = value;
    _controller.add(
      value ? [ConnectivityResult.wifi] : [ConnectivityResult.none],
    );
  }

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      online ? [ConnectivityResult.wifi] : [ConnectivityResult.none];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  void dispose() {
    _controller.close();
  }
}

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

class _MockWeeklyPlanSource extends Mock implements FirestoreWeeklyPlanSource {}

class _MockPlannedMealSource extends Mock
    implements FirestorePlannedMealSource {}

class _MockCustomFoodSource extends Mock implements FirestoreCustomFoodSource {}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late _FakeFirebaseAuth fakeAuth;
  late _InMemoryFirestore fakeFirestore;
  late _FakeConnectivity fakeConnectivity;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    fakeAuth = _FakeFirebaseAuth();
    fakeFirestore = _InMemoryFirestore();
    fakeConnectivity = _FakeConnectivity();
  });

  tearDown(() async {
    fakeAuth.dispose();
    fakeConnectivity.dispose();
    await db.close();
  });

  Widget buildApp() {
    final workoutSource = _MockWorkoutSource();
    final exerciseSource = _MockExerciseSource();
    final mealSource = _MockMealSource();
    final waterSource = _MockWaterSource();
    final sleepSource = _MockSleepSource();
    final moodSource = _MockMoodSource();
    final habitSource = _MockHabitSource();
    final goalsSource = _MockGoalsSource();
    final bodyMetricSource = _MockBodyMetricSource();
    final setLogSource = _MockSetLogSource();
    final weeklyPlanSource = _MockWeeklyPlanSource();
    final plannedMealSource = _MockPlannedMealSource();
    final customFoodSource = _MockCustomFoodSource();

    void wireCollection(dynamic mockSource, String name) {
      when(() => mockSource.upsert(any())).thenAnswer((inv) async {
        final data = inv.positionalArguments.first as Map<String, dynamic>;
        fakeFirestore.put(name, data['userId'] as String, data);
      });
      when(() => mockSource.fetchChangedSince(any(), any())).thenAnswer(
        (inv) async => fakeFirestore.changedSince(
          name,
          inv.positionalArguments[0] as String,
          inv.positionalArguments[1] as DateTime,
        ),
      );
    }

    wireCollection(workoutSource, 'workouts');
    wireCollection(exerciseSource, 'workoutExercises');
    wireCollection(mealSource, 'meals');
    wireCollection(waterSource, 'waterLogs');
    wireCollection(sleepSource, 'sleepLogs');
    wireCollection(moodSource, 'moodEntries');
    wireCollection(habitSource, 'habitCompletions');
    wireCollection(goalsSource, 'goals');
    wireCollection(bodyMetricSource, 'bodyMetrics');
    wireCollection(setLogSource, 'setLogs');
    wireCollection(weeklyPlanSource, 'weeklyPlans');
    wireCollection(plannedMealSource, 'plannedMeals');
    wireCollection(customFoodSource, 'customFoods');

    return ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        firebaseAuthProvider.overrideWithValue(fakeAuth),
        authStateProvider.overrideWith((ref) => fakeAuth.authStateChanges()),
        firestoreWorkoutSourceProvider.overrideWithValue(workoutSource),
        firestoreWorkoutExerciseSourceProvider
            .overrideWithValue(exerciseSource),
        firestoreMealSourceProvider.overrideWithValue(mealSource),
        firestoreWaterLogSourceProvider.overrideWithValue(waterSource),
        firestoreSleepLogSourceProvider.overrideWithValue(sleepSource),
        firestoreMoodEntrySourceProvider.overrideWithValue(moodSource),
        firestoreHabitCompletionSourceProvider.overrideWithValue(habitSource),
        firestoreGoalsSourceProvider.overrideWithValue(goalsSource),
        firestoreBodyMetricSourceProvider.overrideWithValue(bodyMetricSource),
        firestoreSetLogSourceProvider.overrideWithValue(setLogSource),
        firestoreWeeklyPlanSourceProvider.overrideWithValue(weeklyPlanSource),
        firestorePlannedMealSourceProvider.overrideWithValue(plannedMealSource),
        firestoreCustomFoodSourceProvider.overrideWithValue(customFoodSource),
        connectivityStreamProvider.overrideWith(
          (ref) => fakeConnectivity.onConnectivityChanged.map(
            (r) => r.any((e) => e != ConnectivityResult.none),
          ),
        ),
        syncServiceProvider.overrideWith((ref) {
          final service = SyncService(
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
            weeklyPlanSource: weeklyPlanSource,
            plannedMealSource: plannedMealSource,
            customFoodSource: customFoodSource,
            currentUserId: () => fakeAuth.currentUser?.uid,
            prefs: prefs,
            connectivity: fakeConnectivity,
            delay: (_) async {},
            onStateChanged: (next) =>
                ref.read(syncStateProvider.notifier).update(next),
          );
          ref.onDispose(service.dispose);
          return service;
        }),
      ],
      child: const DailyVitaApp(),
    );
  }

  testWidgets(
    'Scenario A & C: auth guard, offline workout add -> pending -> online sync to fake Firestore, logout keeps local data',
    (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Signed-out user is redirected to Login
      expect(find.text('Welcome back'), findsOneWidget);

      // Sign in
      await fakeAuth.signInWithEmailAndPassword(
        email: 'alex@example.com',
        password: 'password123',
      );
      await db.userGoalsDao.insertUserGoal(
        UserGoalsCompanion.insert(
          id: 'goal-e2e',
          userId: 'user-e2e',
          calorieGoal: 2000,
          waterGoal: 8,
          sleepGoal: 8.0,
          onboardingDone: const drift.Value(true),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      await tester.pumpAndSettle();

      // Dashboard appears
      expect(find.textContaining('Alex'), findsOneWidget);

      // Go offline and add a workout via repository
      fakeConnectivity.setOnline(false);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DailyVitaApp)),
      );
      await container.read(workoutRepositoryProvider).addWorkout(
            userId: 'user-e2e',
            name: 'Offline Push Day',
            type: WorkoutType.strength,
            durationMin: 40,
            performedAt: DateTime.now(),
          );
      await container.read(syncServiceProvider).syncNow();
      await tester.pumpAndSettle();

      expect(container.read(syncStateProvider).pendingCount, greaterThan(0));
      expect(
        fakeFirestore.store['users/user-e2e/workouts'] ?? const {},
        isEmpty,
      );

      // Go online and sync
      fakeConnectivity.setOnline(true);
      await container.read(syncServiceProvider).syncNow();
      await tester.pumpAndSettle();

      final remoteWorkouts =
          fakeFirestore.store['users/user-e2e/workouts'] ?? const {};
      expect(remoteWorkouts.length, 1);
      expect(remoteWorkouts.values.first['name'], 'Offline Push Day');

      // Logout returns to login and keeps local Drift data
      await container.read(authRepositoryProvider).logout();
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      final localWorkouts =
          await db.workoutDao.watchActiveWorkouts('user-e2e').first;
      expect(localWorkouts, hasLength(1));
    },
  );

  testWidgets(
    'Scenario B: meal CRUD (create, edit, delete, undo) updates Dashboard calories',
    (tester) async {
      await fakeAuth.signInWithEmailAndPassword(
        email: 'alex@example.com',
        password: 'password123',
      );
      await db.userGoalsDao.insertUserGoal(
        UserGoalsCompanion.insert(
          id: 'goal-e2e-2',
          userId: 'user-e2e',
          calorieGoal: 2000,
          waterGoal: 8,
          sleepGoal: 8.0,
          onboardingDone: const drift.Value(true),
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(DailyVitaApp)),
      );
      final mealRepo = container.read(mealRepositoryProvider);

      // Create meal with amount
      final createRes = await mealRepo.addMeal(
        userId: 'user-e2e',
        name: 'Chicken breast',
        mealType: MealType.lunch,
        calories: 250,
        quantityAmount: 150,
        loggedAt: DateTime.now(),
      );
      final mealId = createRes.dataOrNull!;
      await tester.pumpAndSettle();
      expect(find.text('250'), findsOneWidget);

      // Edit meal
      final created = (await mealRepo.getMealById(mealId))!;
      await mealRepo.updateMeal(
        existing: created,
        name: 'Chicken breast',
        mealType: MealType.lunch,
        calories: 380,
        proteinG: 46,
        carbsG: 0,
        fatG: 5,
        quantityAmount: 220,
        loggedAt: created.loggedAt,
      );
      await tester.pumpAndSettle();
      expect(find.text('380'), findsOneWidget);

      // Delete and Undo
      await mealRepo.deleteMeal(mealId);
      await tester.pumpAndSettle();
      expect(find.text('0'), findsAtLeastNWidgets(1));

      await mealRepo.restoreMeal(mealId);
      await tester.pumpAndSettle();
      expect(find.text('380'), findsOneWidget);
    },
  );
}
