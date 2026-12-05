import 'package:daily_vita/core/theme/app_theme.dart';
import 'package:daily_vita/data/local/app_database.dart';
import 'package:daily_vita/data/local/daos/custom_foods_dao.dart';
import 'package:daily_vita/data/local/daos/meals_dao.dart';
import 'package:daily_vita/data/local/daos/planned_meals_dao.dart';
import 'package:daily_vita/data/local/tables.dart';
import 'package:daily_vita/data/models/custom_food_model.dart';
import 'package:daily_vita/data/models/planned_meal_model.dart';
import 'package:daily_vita/data/repositories/custom_food_repository.dart';
import 'package:daily_vita/data/repositories/meal_repository.dart';
import 'package:daily_vita/data/repositories/planned_meal_repository.dart';
import 'package:daily_vita/domain/entities/sync_metadata.dart';
import 'package:daily_vita/domain/meal_nutrition_scaler.dart';
import 'package:daily_vita/domain/meal_planner_calculator.dart';
import 'package:daily_vita/presentation/nutrition/meal_planner_screen.dart';
import 'package:daily_vita/presentation/nutrition/widgets/food_picker_sheet.dart';
import 'package:daily_vita/presentation/profile/profile_view_model.dart';
import 'package:daily_vita/providers/app_providers.dart';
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

  group('MealPlannerCalculator & validation unit tests', () {
    final baseTime = DateTime(2026, 12, 4, 8, 0);

    PlannedMeal makePlanned(
      String id, {
      MealType type = MealType.breakfast,
      int calories = 500,
      double protein = 30,
      double carbs = 50,
      double fat = 15,
      PlannedMealStatus status = PlannedMealStatus.planned,
    }) {
      return PlannedMeal(
        id: id,
        userId: 'u1',
        plannedDate: DateTime(2026, 12, 4),
        mealType: type,
        name: 'Meal $id',
        quantityAmount: 200,
        quantityUnit: MealQuantityUnit.g,
        calories: calories,
        proteinG: protein,
        carbsG: carbs,
        fatG: fat,
        status: status,
        loggedMealId: null,
        createdAt: baseTime,
        updatedAt: baseTime,
        isDeleted: false,
        syncStatus: SyncStatus.synced,
      );
    }

    test(
      'summarizes plan totals, goal comparison hints, and next unlogged meal',
      () {
        final validGoals = UserGoal(
          id: 'g1',
          userId: 'u1',
          calorieGoal: 2000,
          waterGoal: 8,
          sleepGoal: 8.0,
          bodyWeightKg: 70,
          proteinGoalG: 140,
          carbsGoalG: 200,
          fatGoalG: 60,
          onboardingDone: true,
          createdAt: baseTime,
          updatedAt: baseTime,
          isDeleted: false,
          syncStatus: SyncStatus.synced,
        );

        // Under 85% (< 1700): 1680 -> "About 320 kcal under your goal"
        final under = MealPlannerCalculator.summarizeDay(
          meals: [makePlanned('1', calories: 1680)],
          goals: validGoals,
        );
        expect(under.totalCalories, 1680);
        expect(under.goalHint, 'About 320 kcal under your goal');

        // Within 85-115% (1900) -> no hint
        final onTarget = MealPlannerCalculator.summarizeDay(
          meals: [makePlanned('1', calories: 1900)],
          goals: validGoals,
        );
        expect(onTarget.goalHint, isNull);

        // Over 115% (> 2300): 2450 -> "About 450 kcal over your goal"
        final over = MealPlannerCalculator.summarizeDay(
          meals: [makePlanned('1', calories: 2450)],
          goals: validGoals,
        );
        expect(over.goalHint, 'About 450 kcal over your goal');

        // Next unlogged meal orders by MealType slot
        final next = MealPlannerCalculator.nextUnloggedMeal([
          makePlanned(
            'd',
            type: MealType.dinner,
            status: PlannedMealStatus.planned,
          ),
          makePlanned(
            'b',
            type: MealType.breakfast,
            status: PlannedMealStatus.logged,
          ),
          makePlanned(
            'l',
            type: MealType.lunch,
            status: PlannedMealStatus.planned,
          ),
        ]);
        expect(next?.id, 'l');
      },
    );

    test('CustomFoodRepository validates caloriesPer100 and defaultAmount', () {
      expect(
        CustomFoodRepository.validate(
          name: 'Oats',
          caloriesPer100: 1001,
          proteinPer100: 10,
          carbsPer100: 60,
          fatPer100: 5,
          defaultAmount: 50,
        ),
        isNotNull,
      );
      expect(
        CustomFoodRepository.validate(
          name: 'Oats',
          caloriesPer100: 380,
          proteinPer100: 13,
          carbsPer100: 67,
          fatPer100: 7,
          defaultAmount: 0,
        ),
        isNotNull,
      );
      expect(
        CustomFoodRepository.validate(
          name: 'Oats',
          caloriesPer100: 380,
          proteinPer100: 13,
          carbsPer100: 67,
          fatPer100: 7,
          defaultAmount: 5001,
        ),
        isNotNull,
      );
      expect(
        CustomFoodRepository.validate(
          name: 'Oats',
          caloriesPer100: 380,
          proteinPer100: 13,
          carbsPer100: 67,
          fatPer100: 7,
          defaultAmount: 50,
        ),
        isNull,
      );
    });

    test('models round-trip PlannedMealModel & CustomFoodModel cleanly', () {
      final planned = makePlanned('pm1');
      final pmMap = PlannedMealModel.fromDrift(planned).toMap();
      final pmParsed = PlannedMealModel.fromMap(pmMap);
      expect(pmParsed.id, 'pm1');
      expect(pmParsed.status, PlannedMealStatus.planned);
      expect(pmParsed.quantityUnit, MealQuantityUnit.g);

      final food = CustomFood(
        id: 'cf1',
        userId: 'u1',
        name: 'Greek Yogurt',
        caloriesPer100: 97,
        proteinPer100: 9,
        carbsPer100: 3.6,
        fatPer100: 5,
        defaultAmount: 150,
        unit: MealQuantityUnit.g,
        isFavorite: true,
        createdAt: baseTime,
        updatedAt: baseTime,
        isDeleted: false,
        syncStatus: SyncStatus.synced,
      );
      final cfMap = CustomFoodModel.fromDrift(food).toMap();
      final cfParsed = CustomFoodModel.fromMap(cfMap);
      expect(cfParsed.name, 'Greek Yogurt');
      expect(cfParsed.isFavorite, isTrue);
      expect(cfParsed.caloriesPer100, 97);
    });
  });

  group('Drift repositories & v6->v7 migration tests', () {
    late AppDatabase db;
    late PlannedMealRepository planRepo;
    late MealRepository mealRepo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      planRepo = PlannedMealRepository(db, PlannedMealsDao(db), MealsDao(db));
      mealRepo = MealRepository(MealsDao(db));
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'logPlannedMeal creates 1 meal and marks plan logged; undo reverts both',
      () async {
        final today = DateTime(2026, 12, 4);
        final addRes = await planRepo.addPlannedMeal(
          userId: 'u1',
          plannedDate: today,
          mealType: MealType.lunch,
          name: 'Chicken Bowl',
          calories: 520,
          proteinG: 42,
          carbsG: 48,
          fatG: 14,
          quantityAmount: 300,
          quantityUnit: MealQuantityUnit.g,
        );
        final plannedId = addRes.when(success: (id) => id, failure: (_) => '');
        expect(plannedId, isNotEmpty);

        final planned = (await planRepo.getById(plannedId))!;
        final logRes = await planRepo.logPlannedMeal(
          planned,
          loggedAt: DateTime(2026, 12, 4, 12, 30),
        );
        final logged = logRes.when(success: (r) => r, failure: (_) => null)!;

        final updatedPlan = (await planRepo.getById(plannedId))!;
        expect(updatedPlan.status, PlannedMealStatus.logged);
        expect(updatedPlan.loggedMealId, logged.loggedMealId);

        final mealsToday = await mealRepo.getMealsForDay('u1', today);
        expect(mealsToday, hasLength(1));
        expect(mealsToday.first.name, 'Chicken Bowl');

        // Undo reverts both
        await planRepo.undoLogPlannedMeal(logged);
        final revertedPlan = (await planRepo.getById(plannedId))!;
        expect(revertedPlan.status, PlannedMealStatus.planned);
        expect(revertedPlan.loggedMealId, isNull);

        final mealsAfterUndo = await mealRepo.getMealsForDay('u1', today);
        expect(mealsAfterUndo, isEmpty);
      },
    );

    test(
      'copyDayPlan copies planned meals to target days as planned',
      () async {
        final day1 = DateTime(2026, 12, 4);
        final day2 = DateTime(2026, 12, 5);
        final day3 = DateTime(2026, 12, 6);

        await planRepo.addPlannedMeal(
          userId: 'u1',
          plannedDate: day1,
          mealType: MealType.breakfast,
          name: 'Oatmeal',
          calories: 320,
        );

        final copyRes = await planRepo.copyDayPlan(
          userId: 'u1',
          sourceDay: day1,
          targetDays: [day2, day3],
        );
        expect(copyRes.when(success: (c) => c, failure: (_) => 0), 2);

        final day2Meals = await planRepo.getPlannedMealsForDay('u1', day2);
        final day3Meals = await planRepo.getPlannedMealsForDay('u1', day3);
        expect(day2Meals, hasLength(1));
        expect(day2Meals.first.name, 'Oatmeal');
        expect(day2Meals.first.status, PlannedMealStatus.planned);
        expect(day3Meals, hasLength(1));
      },
    );

    test('migrates v6 database to v7 preserving meals and creating planned_meals & custom_foods', () async {
      final rawDb = sqlite3.sqlite3.openInMemory();
      rawDb.execute('''
        CREATE TABLE workouts (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          duration_min INTEGER NOT NULL,
          notes TEXT,
          performed_at INTEGER NOT NULL,
          is_routine INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE workout_exercises (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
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
          order_index INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE meals (
          id TEXT NOT NULL PRIMARY KEY,
          user_id TEXT NOT NULL,
          name TEXT NOT NULL,
          meal_type TEXT NOT NULL,
          calories INTEGER NOT NULL,
          protein_g REAL NOT NULL DEFAULT 0,
          carbs_g REAL NOT NULL DEFAULT 0,
          fat_g REAL NOT NULL DEFAULT 0,
          quantity_amount REAL,
          quantity_unit TEXT,
          notes TEXT,
          logged_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          sync_status TEXT NOT NULL DEFAULT 'pending'
        );
        CREATE TABLE water_logs (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, glasses INTEGER NOT NULL, logged_at INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE sleep_logs (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, hours REAL NOT NULL, logged_at INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE mood_entries (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, mood INTEGER NOT NULL, energy INTEGER NOT NULL, note TEXT, logged_at INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE habit_completions (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, habit_key TEXT NOT NULL, date INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE user_goals (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, calorie_goal INTEGER NOT NULL, water_goal INTEGER NOT NULL, sleep_goal REAL NOT NULL, body_weight_kg REAL, protein_goal_g INTEGER, carbs_goal_g INTEGER, fat_goal_g INTEGER, sex TEXT, birth_year INTEGER, height_cm REAL, activity_level TEXT, goal_type TEXT, onboarding_done INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE body_metrics (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, weight_kg REAL NOT NULL, logged_at INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE set_logs (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, workout_id TEXT NOT NULL, exercise_id TEXT NOT NULL, set_index INTEGER NOT NULL, reps INTEGER, weight_kg REAL, duration_sec INTEGER, distance_km REAL, is_personal_best INTEGER NOT NULL DEFAULT 0, completed_at INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        CREATE TABLE weekly_plans (id TEXT NOT NULL PRIMARY KEY, user_id TEXT NOT NULL, day_of_week INTEGER NOT NULL, routine_id TEXT, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_deleted INTEGER NOT NULL DEFAULT 0, sync_status TEXT NOT NULL DEFAULT 'pending');
        INSERT INTO meals (id, user_id, name, meal_type, calories, logged_at, created_at, updated_at)
        VALUES ('m-old', 'u1', 'Old Rice & Curry', 'lunch', 550, 1733300000, 1733300000, 1733300000);
        PRAGMA user_version = 6;
      ''');

      final migrated = AppDatabase(NativeDatabase.opened(rawDb));
      addTearDown(migrated.close);

      final meals = await migrated.mealsDao.watchActiveMeals('u1').first;
      expect(meals, hasLength(1));
      expect(meals.first.name, 'Old Rice & Curry');

      final cfRepo = CustomFoodRepository(migrated.customFoodsDao);
      final cfRes = await cfRepo.addCustomFood(
        userId: 'u1',
        name: 'Homemade Dal',
        caloriesPer100: 116,
        defaultAmount: 150,
        isFavorite: true,
      );
      expect(cfRes.isSuccess, isTrue);
    });
  });

  group('Meal Planner & Food Picker widget tests', () {
    late AppDatabase db;
    late PlannedMealRepository planRepo;
    late CustomFoodRepository foodRepo;
    late MealRepository mealRepo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      planRepo = PlannedMealRepository(db, PlannedMealsDao(db), MealsDao(db));
      foodRepo = CustomFoodRepository(CustomFoodsDao(db));
      mealRepo = MealRepository(MealsDao(db));
    });

    tearDown(() async {
      await db.close();
    });

    Widget wrapWithApp(Widget child) {
      return ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          currentUserIdProvider.overrideWithValue('u1'),
          plannedMealRepositoryProvider.overrideWithValue(planRepo),
          customFoodRepositoryProvider.overrideWithValue(foodRepo),
          mealRepositoryProvider.overrideWithValue(mealRepo),
          profileGoalsProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp(theme: AppTheme.light, home: child),
      );
    }

    testWidgets(
      'empty plan shows helpful empty state and 7-day strip selects days',
      (tester) async {
        await tester.pumpWidget(wrapWithApp(const MealPlannerScreen()));
        await tester.pumpAndSettle();

        expect(find.textContaining('Nothing planned for'), findsOneWidget);
        expect(find.text('Plan a meal'), findsAtLeastNWidgets(1));

        // Tap tomorrow in the 7-day strip
        final tomorrow = DateTime.now().add(const Duration(days: 1));
        await tester.tap(find.text('${tomorrow.day}').first);
        await tester.pumpAndSettle();

        expect(find.textContaining('Nothing planned for'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );

    testWidgets(
      'Log it updates planned meal to Logged and Copy day shows confirmation',
      (tester) async {
        final today = DateTime.now();
        await planRepo.addPlannedMeal(
          userId: 'u1',
          plannedDate: today,
          mealType: MealType.breakfast,
          name: 'Egg Toast',
          calories: 340,
          proteinG: 18,
          carbsG: 30,
          fatG: 14,
        );

        await tester.pumpWidget(wrapWithApp(const MealPlannerScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Egg Toast'), findsOneWidget);
        expect(find.text('Log it'), findsOneWidget);

        // Tap Copy day -> Copy to next 6 days -> Confirm
        await tester.tap(find.text('Copy day'));
        await tester.pumpAndSettle();
        expect(find.text('Copy to next 6 days'), findsOneWidget);
        await tester.tap(find.text('Copy to next 6 days'));
        await tester.pumpAndSettle();
        expect(find.text('Confirm copy'), findsOneWidget);
        await tester.tap(find.text('Copy'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Now tap Log it
        await tester.tap(find.text('Log it'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Logged'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);

        final loggedMeals = await tester.runAsync(
          () => mealRepo.getMealsForDay('u1', today),
        );
        expect(loggedMeals, hasLength(1));
        expect(loggedMeals!.first.name, 'Egg Toast');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
    );

    testWidgets('favorites appear first in FoodPickerSheet', (tester) async {
      await foodRepo.addCustomFood(
        userId: 'u1',
        name: 'Zebra Shake',
        caloriesPer100: 120,
        defaultAmount: 250,
        isFavorite: true,
      );
      await foodRepo.addCustomFood(
        userId: 'u1',
        name: 'Alpha Bowl',
        caloriesPer100: 180,
        defaultAmount: 200,
        isFavorite: false,
      );

      await tester.pumpWidget(
        wrapWithApp(const Scaffold(body: FoodPickerSheet())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Favorites'), findsOneWidget);
      expect(find.text('Zebra Shake'), findsOneWidget);
      expect(find.text('My Foods'), findsAtLeastNWidgets(1));
      expect(find.text('Alpha Bowl'), findsOneWidget);

      final favTop = tester.getTopLeft(find.text('Zebra Shake')).dy;
      final otherTop = tester.getTopLeft(find.text('Alpha Bowl')).dy;
      expect(favTop, lessThan(otherTop));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    });
  });
}
