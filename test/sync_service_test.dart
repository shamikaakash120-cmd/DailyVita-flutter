import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/remote/firestore_goals_source.dart';
import 'package:daily_vita/data/remote/firestore_habit_completion_source.dart';
import 'package:daily_vita/data/remote/firestore_meal_source.dart';
import 'package:daily_vita/data/remote/firestore_mood_entry_source.dart';
import 'package:daily_vita/data/remote/firestore_sleep_log_source.dart';
import 'package:daily_vita/data/remote/firestore_water_log_source.dart';
import 'package:daily_vita/data/remote/firestore_workout_exercise_source.dart';
import 'package:daily_vita/data/remote/firestore_workout_source.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/data/sync/sync_service.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockWorkoutSource extends Mock implements FirestoreWorkoutSource {}

class MockExerciseSource extends Mock
    implements FirestoreWorkoutExerciseSource {}

class MockMealSource extends Mock implements FirestoreMealSource {}

class MockWaterSource extends Mock implements FirestoreWaterLogSource {}

class MockSleepSource extends Mock implements FirestoreSleepLogSource {}

class MockMoodSource extends Mock implements FirestoreMoodEntrySource {}

class MockHabitSource extends Mock implements FirestoreHabitCompletionSource {}

class MockGoalsSource extends Mock implements FirestoreGoalsSource {}

class MockConnectivity extends Mock implements Connectivity {}

void main() {
  late AppDatabase db;
  late MockWorkoutSource workoutSource;
  late MockExerciseSource exerciseSource;
  late MockMealSource mealSource;
  late MockWaterSource waterSource;
  late MockSleepSource sleepSource;
  late MockMoodSource moodSource;
  late MockHabitSource habitSource;
  late MockGoalsSource goalsSource;
  late MockConnectivity connectivity;
  late SharedPreferences prefs;
  late List<Duration> recordedDelays;

  setUpAll(() {
    registerFallbackValue(DateTime(2026));
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());

    workoutSource = MockWorkoutSource();
    exerciseSource = MockExerciseSource();
    mealSource = MockMealSource();
    waterSource = MockWaterSource();
    sleepSource = MockSleepSource();
    moodSource = MockMoodSource();
    habitSource = MockHabitSource();
    goalsSource = MockGoalsSource();
    connectivity = MockConnectivity();
    recordedDelays = [];

    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
    when(() => connectivity.onConnectivityChanged)
        .thenAnswer((_) => const Stream.empty());

    // Default stubbing for all remote sources so sync cycles complete cleanly.
    when(() => workoutSource.upsert(any())).thenAnswer((_) async {});
    when(() => exerciseSource.upsert(any())).thenAnswer((_) async {});
    when(() => mealSource.upsert(any())).thenAnswer((_) async {});
    when(() => waterSource.upsert(any())).thenAnswer((_) async {});
    when(() => sleepSource.upsert(any())).thenAnswer((_) async {});
    when(() => moodSource.upsert(any())).thenAnswer((_) async {});
    when(() => habitSource.upsert(any())).thenAnswer((_) async {});
    when(() => goalsSource.upsert(any())).thenAnswer((_) async {});

    when(() => workoutSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => exerciseSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => mealSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => waterSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => sleepSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => moodSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => habitSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
    when(() => goalsSource.fetchChangedSince(any(), any()))
        .thenAnswer((_) async => []);
  });

  tearDown(() async {
    await db.close();
  });

  SyncService createSyncService({String? userId = 'u1'}) {
    return SyncService(
      database: db,
      workoutSource: workoutSource,
      exerciseSource: exerciseSource,
      mealSource: mealSource,
      waterSource: waterSource,
      sleepSource: sleepSource,
      moodSource: moodSource,
      habitSource: habitSource,
      goalsSource: goalsSource,
      currentUserId: () => userId,
      prefs: prefs,
      connectivity: connectivity,
      delay: (d) async => recordedDelays.add(d),
    );
  }

  test('offline write is stored locally as pending', () async {
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);
    final syncService = createSyncService();
    final repo = WorkoutRepository(
      db.workoutDao,
      onSyncRequested: syncService.syncNow,
    );

    final result = await repo.addWorkout(
      userId: 'u1',
      name: 'Offline Tempo Run',
      type: WorkoutType.cardio,
      durationMin: 30,
      performedAt: DateTime(2026, 12, 2, 8, 0),
    );
    await Future<void>.delayed(Duration.zero);

    expect(result.isSuccess, isTrue);
    final pending = await db.workoutDao.getUnsynced('u1');
    expect(pending.length, 1);
    expect(pending.single.syncStatus, SyncStatus.pending);
    expect(syncService.state.status, SyncStatusPhase.offline);
    verifyNever(() => workoutSource.upsert(any()));
  });

  test('sync pushes pending rows and marks them synced', () async {
    final syncService = createSyncService();
    final repo = WorkoutRepository(db.workoutDao);

    await repo.addWorkout(
      userId: 'u1',
      name: 'Morning Lift',
      type: WorkoutType.strength,
      durationMin: 45,
      performedAt: DateTime(2026, 12, 2, 9, 0),
    );

    await syncService.syncNow();

    verify(() => workoutSource.upsert(any())).called(1);
    expect(await db.workoutDao.getUnsynced('u1'), isEmpty);
    expect(syncService.state.status, SyncStatusPhase.idle);
    expect(syncService.state.pendingCount, 0);
    expect(syncService.state.lastSyncedAt, isNotNull);
  });

  test('failed push marks rows failed and retries with exponential backoff',
      () async {
    when(() => workoutSource.upsert(any())).thenThrow(Exception('Network down'));
    final syncService = createSyncService();
    final repo = WorkoutRepository(db.workoutDao);

    await repo.addWorkout(
      userId: 'u1',
      name: 'HIIT Session',
      type: WorkoutType.home,
      durationMin: 25,
      performedAt: DateTime(2026, 12, 2, 10, 0),
    );

    await syncService.syncNow();

    verify(() => workoutSource.upsert(any())).called(5);
    expect(recordedDelays.length, 4);
    expect(recordedDelays[0], const Duration(milliseconds: 400));
    expect(recordedDelays[1], const Duration(milliseconds: 800));
    expect(recordedDelays[2], const Duration(milliseconds: 1600));
    expect(recordedDelays[3], const Duration(milliseconds: 3200));

    final row = (await db.workoutDao.getUnsynced('u1')).single;
    expect(row.syncStatus, SyncStatus.failed);
    expect(syncService.state.status, SyncStatusPhase.error);
  });

  test('conflict resolution keeps the row with the newest updatedAt', () async {
    final newerLocalTime = DateTime.utc(2026, 12, 2, 12, 0);
    final olderRemoteTime = DateTime.utc(2026, 12, 2, 11, 0);
    final newerRemoteTime = DateTime.utc(2026, 12, 2, 13, 0);

    // Local row is already synced and newer than remote w1; w2 is newer remotely.
    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w1',
        userId: 'u1',
        name: 'Local Newer Name',
        type: WorkoutType.strength,
        durationMin: 40,
        performedAt: newerLocalTime,
        createdAt: olderRemoteTime,
        updatedAt: newerLocalTime,
      ),
    );
    await db.workoutDao.markSynced('w1');

    await db.workoutDao.insertWorkout(
      WorkoutsCompanion.insert(
        id: 'w2',
        userId: 'u1',
        name: 'Local Older Name',
        type: WorkoutType.cardio,
        durationMin: 20,
        performedAt: olderRemoteTime,
        createdAt: olderRemoteTime,
        updatedAt: olderRemoteTime,
      ),
    );
    await db.workoutDao.markSynced('w2');

    when(() => workoutSource.fetchChangedSince('u1', any())).thenAnswer(
      (_) async => [
        {
          'id': 'w1',
          'userId': 'u1',
          'name': 'Remote Stale Name',
          'type': 'strength',
          'durationMin': 30,
          'performedAt': Timestamp.fromDate(olderRemoteTime),
          'createdAt': Timestamp.fromDate(olderRemoteTime),
          'updatedAt': Timestamp.fromDate(olderRemoteTime),
          'isDeleted': false,
        },
        {
          'id': 'w2',
          'userId': 'u1',
          'name': 'Remote Newer Name',
          'type': 'cardio',
          'durationMin': 35,
          'performedAt': Timestamp.fromDate(newerRemoteTime),
          'createdAt': Timestamp.fromDate(olderRemoteTime),
          'updatedAt': Timestamp.fromDate(newerRemoteTime),
          'isDeleted': false,
        },
      ],
    );

    final syncService = createSyncService();
    await syncService.syncNow();

    final w1 = await db.workoutDao.getById('w1');
    final w2 = await db.workoutDao.getById('w2');
    expect(w1?.name, 'Local Newer Name');
    expect(w2?.name, 'Remote Newer Name');
  });

  test('soft delete is pushed to Firestore and marked synced', () async {
    final syncService = createSyncService();
    final repo = WorkoutRepository(db.workoutDao);

    final createResult = await repo.addWorkout(
      userId: 'u1',
      name: 'Stretch Routine',
      type: WorkoutType.home,
      durationMin: 15,
      performedAt: DateTime(2026, 12, 2, 14, 0),
    );
    final id = createResult.dataOrNull!;
    await syncService.syncNow();

    await repo.deleteWorkout(id);
    await syncService.syncNow();

    final captured = verify(() => workoutSource.upsert(captureAny())).captured;
    expect(captured.length, 2);
    final deletePayload = captured.last as Map<String, dynamic>;
    expect(deletePayload['id'], id);
    expect(deletePayload['isDeleted'], isTrue);

    final local = await db.workoutDao.getById(id);
    expect(local?.isDeleted, isTrue);
    expect(local?.syncStatus, SyncStatus.synced);
  });
}
