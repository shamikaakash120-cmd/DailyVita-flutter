import 'package:daily_vita/core/errors/result.dart';
import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/core/validators/form_validators.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/repositories/goals_repository.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/presentation/nutrition/meal_form_screen.dart';
import 'package:daily_vita/presentation/nutrition/nutrition_screen.dart';
import 'package:daily_vita/presentation/nutrition/nutrition_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockMealRepository extends Mock implements MealRepository {}

class MockGoalsRepository extends Mock implements GoalsRepository {}

void main() {
  group('Meal validators', () {
    test('mealCalories validates 1-5000 range', () {
      expect(
        FormValidators.mealCalories('0'),
        'Enter a value between 1 and 5000',
      );
      expect(
        FormValidators.mealCalories('5001'),
        'Enter a value between 1 and 5000',
      );
      expect(
        FormValidators.mealCalories('abc'),
        'Enter a value between 1 and 5000',
      );
      expect(FormValidators.mealCalories('450'), isNull);
    });

    test('mealMacroG rejects negative and > 1000 values', () {
      expect(FormValidators.mealMacroG('-1', label: 'Protein'), isNotNull);
      expect(FormValidators.mealMacroG('1001', label: 'Protein'), isNotNull);
      expect(FormValidators.mealMacroG('', label: 'Protein'), isNull);
      expect(FormValidators.mealMacroG('28.5', label: 'Protein'), isNull);
    });

    test('notInFuture rejects future timestamps', () {
      final now = DateTime(2026, 12, 2, 12, 0);
      expect(
        FormValidators.notInFuture(
          now.add(const Duration(minutes: 5)),
          now: now,
        ),
        'Date and time cannot be in the future',
      );
      expect(
        FormValidators.notInFuture(
          now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        isNull,
      );
    });
  });

  group('NutritionViewModel.buildState unit tests', () {
    Meal makeMeal(String id, MealType type, int calories) {
      final now = DateTime(2026, 12, 2, 12, 0);
      return Meal(
        id: id,
        userId: 'u1',
        name: 'Meal $id',
        mealType: type,
        calories: calories,
        proteinG: 20,
        carbsG: 30,
        fatG: 10,
        notes: null,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
        syncStatus: SyncStatus.pending,
      );
    }

    test('empty day has 0 totals and full default calorieGoal remaining', () {
      final state = NutritionViewModel.buildState(
        selectedDate: DateTime(2026, 12, 2),
        meals: const [],
        goals: null,
      );

      expect(state.totalCalories, 0);
      expect(state.calorieGoal, 2000);
      expect(state.remainingCalories, 2000);
      expect(state.overCalories, 0);
      expect(state.isOver110Percent, isFalse);
    });

    test('over goal computes overCalories and isOver110Percent', () {
      final now = DateTime(2026, 12, 2);
      final state = NutritionViewModel.buildState(
        selectedDate: now,
        meals: [
          makeMeal('m1', MealType.lunch, 1200),
          makeMeal('m2', MealType.dinner, 1100),
        ],
        goals: UserGoal(
          id: 'g1',
          userId: 'u1',
          calorieGoal: 2000,
          waterGoal: 8,
          sleepGoal: 8.0,
          onboardingDone: true,
          createdAt: now,
          updatedAt: now,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
      );

      expect(state.totalCalories, 2300);
      expect(state.remainingCalories, 0);
      expect(state.overCalories, 300);
      expect(state.isOver110Percent, isTrue);
      expect(state.totalProteinG, 40);
    });

    test('goal of 0 does not crash and reports remaining 0', () {
      final now = DateTime(2026, 12, 2);
      final state = NutritionViewModel.buildState(
        selectedDate: now,
        meals: [makeMeal('m1', MealType.snack, 150)],
        goals: UserGoal(
          id: 'g0',
          userId: 'u1',
          calorieGoal: 0,
          waterGoal: 8,
          sleepGoal: 8.0,
          onboardingDone: true,
          createdAt: now,
          updatedAt: now,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        ),
      );

      expect(state.calorieGoal, 0);
      expect(state.remainingCalories, 0);
      expect(state.overCalories, 150);
      expect(state.isOver110Percent, isFalse);
    });
  });

  group('Nutrition widget tests', () {
    late MockMealRepository mealRepo;
    late MockGoalsRepository goalsRepo;

    setUpAll(() {
      registerFallbackValue(DateTime(2026));
    });

    setUp(() {
      mealRepo = MockMealRepository();
      goalsRepo = MockGoalsRepository();
      when(() => goalsRepo.watchGoals(any()))
          .thenAnswer((_) => Stream.value(null));
    });

    testWidgets('empty state appears on a day with no meals', (tester) async {
      when(() => mealRepo.watchMealsForDay('u1', any()))
          .thenAnswer((_) => Stream.value(const []));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            mealRepositoryProvider.overrideWithValue(mealRepo),
            goalsRepositoryProvider.overrideWithValue(goalsRepo),
            todayPlannedMealsStreamProvider
                .overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const NutritionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No meals logged yet'), findsOneWidget);
      expect(find.text('0 of 2000 kcal'), findsOneWidget);
    });

    testWidgets('date selector moves between days and disables next on today', (
      tester,
    ) async {
      when(() => mealRepo.watchMealsForDay('u1', any()))
          .thenAnswer((_) => Stream.value(const []));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            mealRepositoryProvider.overrideWithValue(mealRepo),
            goalsRepositoryProvider.overrideWithValue(goalsRepo),
            todayPlannedMealsStreamProvider
                .overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const NutritionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Today'), findsOneWidget);
      final nextBtnToday = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right),
      );
      expect(nextBtnToday.onPressed, isNull);

      await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tester.pumpAndSettle();

      expect(find.text('Yesterday'), findsOneWidget);
      final nextBtnYesterday = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right),
      );
      expect(nextBtnYesterday.onPressed, isNotNull);
    });

    testWidgets('swiping a meal to delete shows Undo SnackBar and restores', (
      tester,
    ) async {
      final now = DateTime.now();
      final meal = Meal(
        id: 'meal-1',
        userId: 'u1',
        name: 'Oats Bowl',
        mealType: MealType.breakfast,
        calories: 320,
        proteinG: 12,
        carbsG: 50,
        fatG: 6,
        notes: null,
        loggedAt: now,
        createdAt: now,
        updatedAt: now,
        isDeleted: false,
        syncStatus: SyncStatus.pending,
      );

      when(() => mealRepo.watchMealsForDay('u1', any()))
          .thenAnswer((_) => Stream.value([meal]));
      when(() => mealRepo.deleteMeal('meal-1'))
          .thenAnswer((_) async => const Success(null));
      when(() => mealRepo.restoreMeal('meal-1'))
          .thenAnswer((_) async => const Success(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('u1'),
            mealRepositoryProvider.overrideWithValue(mealRepo),
            goalsRepositoryProvider.overrideWithValue(goalsRepo),
            todayPlannedMealsStreamProvider
                .overrideWith((_) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const NutritionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.text('Oats Bowl'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      verify(() => mealRepo.deleteMeal('meal-1')).called(1);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      verify(() => mealRepo.restoreMeal('meal-1')).called(1);
    });

    testWidgets(
      'MealFormScreen shows "Enter a value between 1 and 5000" for calories 0 and fills fields on Quick add',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserIdProvider.overrideWithValue('u1'),
              mealRepositoryProvider.overrideWithValue(mealRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const MealFormScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Chicken breast'));
        await tester.pumpAndSettle();

        expect(
          find.widgetWithText(TextFormField, 'Chicken breast'),
          findsOneWidget,
        );
        expect(find.widgetWithText(TextFormField, '150'), findsOneWidget);

        await tester.ensureVisible(find.text('Total'));
        await tester.tap(find.text('Total'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.widgetWithText(TextFormField, '248'));
        await tester.enterText(find.widgetWithText(TextFormField, '248'), '0');
        await tester.tap(find.text('Save meal'));
        await tester.pumpAndSettle();

        expect(find.text('Enter a value between 1 and 5000'), findsOneWidget);
      },
    );
  });
}
