import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/validators/form_validators.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/repositories/workout_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/presentation/workouts/weekly_plan_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_form_screen.dart';
import 'package:daily_vita/presentation/workouts/workout_form_view_model.dart';
import 'package:daily_vita/presentation/workouts/workout_list_view_model.dart';
import 'package:daily_vita/presentation/workouts/workouts_screen.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

void main() {
  group('Workout & Exercise validators', () {
    test('workoutDuration rejects 0, negatives, non-ints, and > 600', () {
      expect(
        FormValidators.workoutDuration('0'),
        'Duration must be at least 1 minute',
      );
      expect(
        FormValidators.workoutDuration('-5'),
        'Duration must be at least 1 minute',
      );
      expect(FormValidators.workoutDuration('abc'), isNotNull);
      expect(FormValidators.workoutDuration('601'), isNotNull);
      expect(FormValidators.workoutDuration('45'), isNull);
    });

    test('exerciseSets, exerciseReps, and exerciseWeightKg enforce bounds', () {
      expect(FormValidators.exerciseSets('0'), isNotNull);
      expect(FormValidators.exerciseSets('21'), isNotNull);
      expect(FormValidators.exerciseSets('4'), isNull);

      expect(FormValidators.exerciseReps('0'), isNotNull);
      expect(FormValidators.exerciseReps('101'), isNotNull);
      expect(FormValidators.exerciseReps('12'), isNull);

      expect(FormValidators.exerciseWeightKg('-1'), isNotNull);
      expect(FormValidators.exerciseWeightKg('501'), isNotNull);
      expect(FormValidators.exerciseWeightKg('0'), isNull);
      expect(FormValidators.exerciseWeightKg('62.5'), isNull);
    });
  });

  group('Workout ViewModels unit tests', () {
    late MockWorkoutRepository mockRepo;

    setUpAll(() {
      registerFallbackValue(WorkoutType.strength);
      registerFallbackValue(DateTime(2026));
    });

    setUp(() {
      mockRepo = MockWorkoutRepository();
    });

    test('WorkoutListFilterNotifier debounces search and updates type',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container
          .read(workoutListFilterProvider.notifier)
          .setSearchQuery('Bench');
      expect(container.read(workoutListFilterProvider).searchQuery, '');

      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(container.read(workoutListFilterProvider).searchQuery, 'Bench');

      container
          .read(workoutListFilterProvider.notifier)
          .setType(WorkoutType.cardio);
      expect(
        container.read(workoutListFilterProvider).selectedType,
        WorkoutType.cardio,
      );
    });

    test('WorkoutFormNotifier saves and deletes via WorkoutRepository',
        () async {
      when(
        () => mockRepo.saveWorkoutWithExercises(
          userId: any(named: 'userId'),
          existingWorkout: any(named: 'existingWorkout'),
          name: any(named: 'name'),
          type: any(named: 'type'),
          durationMin: any(named: 'durationMin'),
          performedAt: any(named: 'performedAt'),
          notes: any(named: 'notes'),
          exercises: any(named: 'exercises'),
          removedExerciseIds: any(named: 'removedExerciseIds'),
        ),
      ).thenAnswer((_) async => const Success('w-123'));

      when(() => mockRepo.deleteWorkout('w-123'))
          .thenAnswer((_) async => const Success(null));

      final container = ProviderContainer(
        overrides: [
          currentUserIdProvider.overrideWithValue('u1'),
          workoutRepositoryProvider.overrideWithValue(mockRepo),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(workoutFormProvider(null).notifier);
      notifier.setName('Leg Day');
      notifier.setDurationText('50');
      notifier.addExercise(
        const ExerciseDraft(name: 'Squat', sets: 4, reps: 8, weightKg: 80),
      );

      final saveResult = await notifier.save();
      expect(saveResult.isSuccess, isTrue);

      verify(
        () => mockRepo.saveWorkoutWithExercises(
          userId: 'u1',
          existingWorkout: null,
          name: 'Leg Day',
          type: WorkoutType.strength,
          durationMin: 50,
          performedAt: any(named: 'performedAt'),
          notes: '',
          exercises: any(named: 'exercises'),
          removedExerciseIds: const [],
        ),
      ).called(1);

      await container.read(workoutListActionsProvider).deleteWorkout('w-123');
      verify(() => mockRepo.deleteWorkout('w-123')).called(1);
    });
  });

  group('Workouts widget tests', () {
    late MockWorkoutRepository mockRepo;

    setUpAll(() {
      registerFallbackValue(WorkoutType.strength);
      registerFallbackValue(DateTime(2026));
    });

    setUp(() {
      mockRepo = MockWorkoutRepository();
    });

    Workout makeWorkout(String id, String name, WorkoutType type, int min) {
      final now = DateTime(2026, 12, 2, 10, 0);
      return Workout(
        id: id,
        userId: 'u1',
        name: name,
        type: type,
        durationMin: min,
        notes: null,
        performedAt: now,
        isRoutine: false,
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
        syncStatus: SyncStatus.pending,
      );
    }

    testWidgets('empty state appears when user has no workouts',
        (tester) async {
      when(() => mockRepo.watchWorkouts('u1', query: '', type: null))
          .thenAnswer((_) => Stream.value(const []));
      when(() => mockRepo.watchExercisesForUser('u1'))
          .thenAnswer((_) => Stream.value(const []));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            workoutRepositoryProvider.overrideWithValue(mockRepo),
            profileGoalsProvider.overrideWith(
              (_) => Stream<UserGoal?>.value(null),
            ),
            routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WorkoutsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No workouts yet'), findsOneWidget);
      expect(find.text('Create your first workout'), findsOneWidget);
    });

    testWidgets('search and Cardio filter narrow the workout list',
        (tester) async {
      final strength = makeWorkout('w1', 'Upper Push', WorkoutType.strength, 45);
      final cardio = makeWorkout('w2', 'Morning Run', WorkoutType.cardio, 30);

      when(() => mockRepo.watchExercisesForUser('u1'))
          .thenAnswer((_) => Stream.value(const []));
      when(
        () => mockRepo.watchWorkouts(
          'u1',
          query: any(named: 'query'),
          type: any(named: 'type'),
        ),
      ).thenAnswer((invocation) {
        final query =
            (invocation.namedArguments[#query] as String? ?? '').toLowerCase();
        final type = invocation.namedArguments[#type] as WorkoutType?;
        final all = [strength, cardio].where((w) {
          final matchesQuery =
              query.isEmpty || w.name.toLowerCase().contains(query);
          final matchesType = type == null || w.type == type;
          return matchesQuery && matchesType;
        }).toList();
        return Stream.value(all);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            workoutRepositoryProvider.overrideWithValue(mockRepo),
            profileGoalsProvider.overrideWith(
              (_) => Stream<UserGoal?>.value(null),
            ),
            routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WorkoutsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Upper Push'), findsOneWidget);
      expect(find.text('Morning Run'), findsOneWidget);

      await tester.tap(find.text('Cardio'));
      await tester.pumpAndSettle();

      expect(find.text('Upper Push'), findsNothing);
      expect(find.text('Morning Run'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Push');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('No matching workouts'), findsOneWidget);
    });

    testWidgets('swiping a card to delete shows Undo SnackBar and restores',
        (tester) async {
      final workout = makeWorkout('w1', 'Core Flow', WorkoutType.home, 20);
      when(() => mockRepo.watchWorkouts('u1', query: '', type: null))
          .thenAnswer((_) => Stream.value([workout]));
      when(() => mockRepo.watchExercisesForUser('u1'))
          .thenAnswer((_) => Stream.value(const []));
      when(() => mockRepo.deleteWorkout('w1'))
          .thenAnswer((_) async => const Success(null));
      when(() => mockRepo.restoreWorkout('w1'))
          .thenAnswer((_) async => const Success(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            workoutRepositoryProvider.overrideWithValue(mockRepo),
            profileGoalsProvider.overrideWith(
              (_) => Stream<UserGoal?>.value(null),
            ),
            routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WorkoutsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.text('Core Flow'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      verify(() => mockRepo.deleteWorkout('w1')).called(1);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      verify(() => mockRepo.restoreWorkout('w1')).called(1);
    });

    testWidgets(
        'WorkoutFormScreen shows duration 0 error and adds exercise to list',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            workoutRepositoryProvider.overrideWithValue(mockRepo),
            profileGoalsProvider.overrideWith(
              (_) => Stream<UserGoal?>.value(null),
            ),
            routinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const WorkoutFormScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Chest Day');
      await tester.enterText(find.byType(TextFormField).at(1), '0');

      await tester.ensureVisible(find.text('Save workout'));
      await tester.tap(find.text('Save workout'));
      await tester.pumpAndSettle();

      expect(find.text('Duration must be at least 1 minute'), findsOneWidget);

      await tester.ensureVisible(find.text('+ Add exercise'));
      await tester.tap(find.text('+ Add exercise'));
      await tester.pumpAndSettle();

      final sheetFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(sheetFields.at(0), 'Bench Press');
      await tester.enterText(sheetFields.at(1), '4');
      await tester.enterText(sheetFields.at(2), '8');
      await tester.enterText(sheetFields.at(3), '60');

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text('4 sets x 8 reps, 60 kg'), findsOneWidget);
    });
  });
}
